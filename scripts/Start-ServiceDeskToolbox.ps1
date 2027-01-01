<#
.SYNOPSIS
  Menu-driven service desk toolbox: pick a number, run a diagnostic or account action.

.DESCRIPTION
  One launcher for the checks Tier 1 / Tier 2 run all day, grouped by job:

    CONNECTIVITY
      1. Ping / connectivity test
      2. Port test
    USER ACCOUNTS
      3. User lookup (enabled? locked out? password status?)
      4. Unlock a user account
      5. Reset a user password
      6. Find lockout source (which machine keeps locking them?)
    COMPUTERS
      7. Computer lookup (AD info + reachability)

  Options 3-7 need the ActiveDirectory module (RSAT) on a domain-joined
  machine. Options 1-2 work on Windows without RSAT.

  Options 4 and 5 are the only ones that change anything. Both use
  PowerShell ShouldProcess, so they honour -WhatIf and -Confirm, and both
  write an audit log line naming the operator, the target account, and
  the result. Passwords are never written to the log.

  The functions can also be called directly after dot-sourcing this
  script. Dot-sourcing defines the functions and does not open the menu.

.PARAMETER AuditLogPath
  Where to append the audit log for unlocks and password resets.
  Defaults to the SERVICEDESKTOOLBOX_AUDITLOG environment variable when
  that is set; otherwise %LOCALAPPDATA%\ServiceDeskToolbox\audit.log
  (or the temp directory when LOCALAPPDATA is not available).

.EXAMPLE
  .\Start-ServiceDeskToolbox.ps1
  Opens the interactive menu.

.EXAMPLE
  .\Start-ServiceDeskToolbox.ps1 -AuditLogPath '\\fileserver\HelpDesk\ServiceDeskToolbox-audit.log' -Verbose
  Opens the menu and writes the audit trail to a share the team can review.

.EXAMPLE
  . .\Start-ServiceDeskToolbox.ps1
  Unlock-User -Identity jsmith -WhatIf
  Preview an unlock without opening the menu and without changing AD.

.NOTES
  Part of the error404loop powershell-toolbox. Works in Windows
  PowerShell 5.1 and PowerShell 7 on Windows.

  Unlock and password reset need rights to change the target account
  (typically a delegated help desk group, Account Operators, or equivalent).
  Lockout-source lookup needs permission to read the Security event log
  on the PDC emulator.

  Author: Ryan Becker (error404loop) - powershell-toolbox
#>
#Requires -Version 5.1
[CmdletBinding()]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$AuditLogPath
)

Set-StrictMode -Version Latest

$script:ADReady = $false
$script:ToolboxAuditLogPath = $null
$script:ToolboxOperator = $null
$script:DotSourced = ($MyInvocation.InvocationName -eq '.')

function Get-ToolboxOperator {
    <#
    .SYNOPSIS
      Returns the Windows identity of the person running the toolbox.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param()

    try {
        $identity = [System.Security.Principal.WindowsIdentity]::GetCurrent()
        if ($identity -and -not [string]::IsNullOrWhiteSpace($identity.Name)) {
            return $identity.Name
        }
    }
    catch {
        Write-Verbose "Windows identity was not available: $($_.Exception.Message)"
    }

    if (-not [string]::IsNullOrWhiteSpace($env:USERDOMAIN) -and -not [string]::IsNullOrWhiteSpace($env:USERNAME)) {
        return "$($env:USERDOMAIN)\$($env:USERNAME)"
    }
    if (-not [string]::IsNullOrWhiteSpace($env:USER)) {
        return $env:USER
    }
    return [Environment]::UserName
}

function Get-DefaultAuditLogPath {
    <#
    .SYNOPSIS
      Builds the default audit-log path without hardcoding a machine-specific folder.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param()

    $root = $env:LOCALAPPDATA
    if ([string]::IsNullOrWhiteSpace($root)) {
        $root = [System.IO.Path]::GetTempPath()
    }
    return (Join-Path (Join-Path $root 'ServiceDeskToolbox') 'audit.log')
}

function Initialize-Toolbox {
    <#
    .SYNOPSIS
      Loads optional prerequisites and resolves the audit-log path.
    #>
    [CmdletBinding()]
    param(
        [string]$RequestedAuditLogPath
    )

    $script:ToolboxOperator = Get-ToolboxOperator

    if (-not [string]::IsNullOrWhiteSpace($RequestedAuditLogPath)) {
        $script:ToolboxAuditLogPath = $RequestedAuditLogPath
    }
    elseif (-not [string]::IsNullOrWhiteSpace($env:SERVICEDESKTOOLBOX_AUDITLOG)) {
        $script:ToolboxAuditLogPath = $env:SERVICEDESKTOOLBOX_AUDITLOG
        Write-Verbose "Using audit log from SERVICEDESKTOOLBOX_AUDITLOG: $($script:ToolboxAuditLogPath)"
    }
    else {
        $script:ToolboxAuditLogPath = Get-DefaultAuditLogPath
    }

    $onWindows = $true
    if ($PSVersionTable.PSVersion.Major -ge 6) {
        $onWindows = [bool]$IsWindows
    }
    if (-not $onWindows) {
        Write-Warning 'This toolbox is designed for Windows service desk workstations. Connectivity and Active Directory options need Windows cmdlets.'
    }

    $script:ADReady = $false
    if (Get-Module -ListAvailable -Name ActiveDirectory) {
        try {
            Import-Module ActiveDirectory -ErrorAction Stop
            $script:ADReady = $true
            Write-Verbose 'ActiveDirectory module loaded.'
        }
        catch {
            $script:ADReady = $false
            Write-Warning "ActiveDirectory module is installed but failed to load: $($_.Exception.Message)"
        }
    }
    else {
        Write-Verbose 'ActiveDirectory module (RSAT) is not installed. Options 3-7 will be unavailable.'
    }
}

function Write-ToolboxAudit {
    <#
    .SYNOPSIS
      Appends one audit record for a state-changing help desk action.

    .DESCRIPTION
      Records timestamp, operator, computer, action, target, result, and
      a short detail string. Never accepts or writes password material.
      A failure to write the log is reported as a warning; it does not
      hide the result of the AD action that already ran.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('Unlock', 'PasswordReset')]
        [string]$Action,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Target,

        [Parameter(Mandatory)]
        [ValidateSet('Success', 'Failed', 'Declined', 'WhatIf', 'Skipped')]
        [string]$Result,

        [Parameter()]
        [string]$Detail = ''
    )

    $computer = $env:COMPUTERNAME
    if ([string]::IsNullOrWhiteSpace($computer)) {
        $computer = [Environment]::MachineName
    }

    $operator = $script:ToolboxOperator
    if ([string]::IsNullOrWhiteSpace($operator)) {
        $operator = Get-ToolboxOperator
    }

    $safeDetail = ($Detail -replace '[\r\n]+', ' ').Trim()
    $line = '{0:o} Operator={1} Computer={2} Action={3} Target={4} Result={5} Detail={6}' -f `
        (Get-Date), $operator, $computer, $Action, $Target, $Result, $safeDetail

    Write-Verbose "Audit: $line"

    try {
        $directory = Split-Path -Path $script:ToolboxAuditLogPath -Parent
        if (-not [string]::IsNullOrWhiteSpace($directory) -and -not (Test-Path -LiteralPath $directory)) {
            # Parent -WhatIf must not skip the audit trail of the WhatIf itself.
            New-Item -Path $directory -ItemType Directory -Force -ErrorAction Stop -WhatIf:$false -Confirm:$false | Out-Null
        }
        Add-Content -LiteralPath $script:ToolboxAuditLogPath -Value $line -Encoding UTF8 -ErrorAction Stop -WhatIf:$false -Confirm:$false
    }
    catch {
        Write-Warning "The $Action on '$Target' finished with result $Result, but the audit log could not be written to '$($script:ToolboxAuditLogPath)': $($_.Exception.Message)"
    }
}

function Wait-Menu {
    <#
    .SYNOPSIS
      Pauses so the technician can read the last result before the menu redraws.
    #>
    [CmdletBinding()]
    param()

    Write-Host ''
    Read-Host 'Press Enter to return to the menu' | Out-Null
}

function Test-ActiveDirectoryReady {
    <#
    .SYNOPSIS
      Returns $true when the ActiveDirectory module is loaded.

    .DESCRIPTION
      Writes a yellow explanation and returns $false when RSAT is missing,
      so menu options 3-7 can stop without throwing.
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param()

    if ($script:ADReady) {
        return $true
    }

    Write-Host 'This option needs the ActiveDirectory module (RSAT) - not found on this machine.' -ForegroundColor Yellow
    return $false
}

function Test-SecureStringEqual {
    <#
    .SYNOPSIS
      Compares two SecureString values without leaving plaintext behind.

    .DESCRIPTION
      Used by the password-reset menu to confirm the technician typed the
      same password twice. The unmanaged buffers are zeroed in a finally
      block. The plaintext is never written to the host or the audit log.
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)]
        [SecureString]$Left,

        [Parameter(Mandatory)]
        [SecureString]$Right
    )

    if ($Left.Length -ne $Right.Length) {
        return $false
    }

    $leftPtr = [IntPtr]::Zero
    $rightPtr = [IntPtr]::Zero
    $leftPlain = $null
    $rightPlain = $null
    try {
        $leftPtr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($Left)
        $rightPtr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($Right)
        $leftPlain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($leftPtr)
        $rightPlain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($rightPtr)
        return ($leftPlain -ceq $rightPlain)
    }
    finally {
        if ($leftPtr -ne [IntPtr]::Zero) {
            [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($leftPtr)
        }
        if ($rightPtr -ne [IntPtr]::Zero) {
            [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($rightPtr)
        }
        $leftPlain = $null
        $rightPlain = $null
    }
}

function Read-ToolboxIdentity {
    <#
    .SYNOPSIS
      Prompts for a non-empty identity when the caller did not pass one.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [string]$Prompt,

        [Parameter()]
        [string]$Identity
    )

    if (-not [string]::IsNullOrWhiteSpace($Identity)) {
        return $Identity.Trim()
    }

    $entered = Read-Host $Prompt
    if ([string]::IsNullOrWhiteSpace($entered)) {
        return $null
    }
    return $entered.Trim()
}

# ---------------------------------------------------------------- connectivity
function Invoke-PingTest {
    <#
    .SYNOPSIS
      Resolves a host name and pings it four times.

    .PARAMETER ComputerName
      Host name or IP address. When omitted, the function prompts for it.
    #>
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$ComputerName
    )

    $target = Read-ToolboxIdentity -Prompt 'Hostname or IP to ping' -Identity $ComputerName
    if (-not $target) { return }

    try {
        $dns = Resolve-DnsName -Name $target -Type A -ErrorAction Stop |
            Select-Object -First 1
        $ip = $null
        if ($dns.PSObject.Properties['IPAddress']) {
            $ip = $dns.IPAddress
        }
        Write-Host "DNS: $target -> $ip" -ForegroundColor Cyan
    }
    catch {
        Write-Host "DNS: could not resolve '$target' (pinging the name anyway)" -ForegroundColor Yellow
        Write-Verbose $_.Exception.Message
    }

    $sent = 4
    try {
        $replies = @(Test-Connection -ComputerName $target -Count $sent -ErrorAction Stop)
    }
    catch {
        Write-Verbose "Test-Connection failed for '$target': $($_.Exception.Message)"
        $replies = @()
    }

    if ($replies.Count -gt 0) {
        Write-Host "UP   - $($replies.Count) of $sent replies from $target" -ForegroundColor Green
    }
    else {
        Write-Host "DOWN - no replies from $target" -ForegroundColor Red
    }
}

function Test-Port {
    <#
    .SYNOPSIS
      Tests whether a TCP port accepts a connection.

    .PARAMETER ComputerName
      Host name or IP address. When omitted, the function prompts for it.

    .PARAMETER Port
      TCP port 1-65535. When omitted, the function prompts for it.
    #>
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$ComputerName,

        [Parameter()]
        [int]$Port
    )

    $target = Read-ToolboxIdentity -Prompt 'Hostname or IP' -Identity $ComputerName
    if (-not $target) { return }

    $portNumber = $Port
    if (-not $PSBoundParameters.ContainsKey('Port')) {
        $portText = Read-Host 'Port (common: 80 web, 443 https, 3389 RDP, 5985 WinRM)'
        $parsed = 0
        if (-not [int]::TryParse($portText, [ref]$parsed) -or $parsed -lt 1 -or $parsed -gt 65535) {
            Write-Host "'$portText' is not a valid port number." -ForegroundColor Red
            return
        }
        $portNumber = $parsed
    }
    elseif ($portNumber -lt 1 -or $portNumber -gt 65535) {
        Write-Host "'$portNumber' is not a valid port number." -ForegroundColor Red
        return
    }

    Write-Host "Testing $target port $portNumber ..."
    try {
        $result = Test-NetConnection -ComputerName $target -Port $portNumber -WarningAction SilentlyContinue -ErrorAction Stop
    }
    catch {
        Write-Host "Port test failed: $($_.Exception.Message)" -ForegroundColor Red
        return
    }

    $source = $null
    if ($result.PSObject.Properties['SourceAddress'] -and $result.SourceAddress) {
        if ($result.SourceAddress.PSObject.Properties['IPAddress']) {
            $source = $result.SourceAddress.IPAddress
        }
        else {
            $source = [string]$result.SourceAddress
        }
    }

    if ($result.TcpTestSucceeded) {
        Write-Host "OPEN   - $target`:$portNumber accepted a connection from $source" -ForegroundColor Green
    }
    else {
        Write-Host "CLOSED - $target`:$portNumber did not accept a connection (host down, service down, or firewalled)" -ForegroundColor Red
    }
}

# --------------------------------------------------------------- user accounts
function Get-UserStatus {
    <#
    .SYNOPSIS
      Looks up an Active Directory user and returns lockout and password status.

    .PARAMETER Identity
      sAMAccountName of the user. When omitted, the function prompts for it.

    .OUTPUTS
      PSCustomObject with the fields the menu prints, or $null when the
      lookup cannot run.
    #>
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter()]
        [string]$Identity
    )

    if (-not (Test-ActiveDirectoryReady)) { return $null }

    $id = Read-ToolboxIdentity -Prompt 'Username (sAMAccountName)' -Identity $Identity
    if (-not $id) { return $null }

    try {
        $user = Get-ADUser -Identity $id -ErrorAction Stop -Properties @(
            'Enabled', 'LockedOut', 'PasswordLastSet', 'PasswordNeverExpires',
            'PasswordExpired', 'BadLogonCount', 'LastBadPasswordAttempt',
            'LastLogonDate', 'AccountExpirationDate', 'Title', 'Department',
            'EmailAddress', 'Manager', 'whenCreated')
    }
    catch {
        Write-Host "User '$id' not found. $($_.Exception.Message)" -ForegroundColor Red
        Write-Verbose $_.Exception.Message
        return $null
    }

    $expires = 'Unknown'
    if ($user.PasswordNeverExpires) {
        $expires = 'Never (PasswordNeverExpires set)'
    }
    elseif ($user.PasswordLastSet) {
        try {
            $policy = Get-ADDefaultDomainPasswordPolicy -ErrorAction Stop
            $expires = ($user.PasswordLastSet + $policy.MaxPasswordAge).ToString('g')
        }
        catch {
            $expires = 'Unknown (could not read domain password policy)'
            Write-Verbose "Get-ADDefaultDomainPasswordPolicy failed: $($_.Exception.Message)"
        }
    }

    $status = [PSCustomObject]@{
        Name            = $user.Name
        Username        = $user.SamAccountName
        Enabled         = $user.Enabled
        LockedOut       = $user.LockedOut
        Title           = $user.Title
        Department      = $user.Department
        Email           = $user.EmailAddress
        PasswordLastSet = $user.PasswordLastSet
        PasswordExpires = $expires
        PasswordExpired = $user.PasswordExpired
        BadLogonCount   = $user.BadLogonCount
        LastBadAttempt  = $user.LastBadPasswordAttempt
        LastLogon       = $user.LastLogonDate
        AccountExpires  = $user.AccountExpirationDate
        Created         = $user.whenCreated
    }

    $status | Format-List | Out-Host

    if ($user.LockedOut) {
        Write-Host '>> ACCOUNT IS LOCKED OUT - option 4 unlocks it, option 6 finds out why.' -ForegroundColor Red
    }
    if (-not $user.Enabled) {
        Write-Host '>> Account is DISABLED.' -ForegroundColor Yellow
    }
    if ($user.PasswordExpired) {
        Write-Host '>> Password is EXPIRED - option 5 resets it.' -ForegroundColor Yellow
    }

    return $status
}

function Unlock-User {
    <#
    .SYNOPSIS
      Unlocks a locked Active Directory user account.

    .DESCRIPTION
      Looks the account up first. If it is not locked, nothing is changed.
      The unlock itself is gated by ShouldProcess, so -WhatIf shows the
      change without making it and -Confirm asks before it runs. Because
      ConfirmImpact is High, an interactive session asks for confirmation
      by default. Successful, failed, declined, and WhatIf outcomes are
      written to the audit log.

    .PARAMETER Identity
      sAMAccountName of the user. When omitted, the function prompts for it.

    .EXAMPLE
      Unlock-User -Identity jsmith
      Asks for confirmation, then unlocks jsmith if the account is locked.

    .EXAMPLE
      Unlock-User -Identity jsmith -WhatIf
      Shows that jsmith would be unlocked. Active Directory is not changed.
    #>
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
    [OutputType([pscustomobject])]
    param(
        [Parameter()]
        [string]$Identity
    )

    if (-not (Test-ActiveDirectoryReady)) { return $null }

    $id = Read-ToolboxIdentity -Prompt 'Username to unlock (sAMAccountName)' -Identity $Identity
    if (-not $id) { return $null }

    try {
        $user = Get-ADUser -Identity $id -ErrorAction Stop -Properties LockedOut
    }
    catch {
        Write-Host "User '$id' not found. $($_.Exception.Message)" -ForegroundColor Red
        Write-ToolboxAudit -Action Unlock -Target $id -Result Failed -Detail $_.Exception.Message
        return $null
    }

    if (-not $user.LockedOut) {
        Write-Host "$($user.Name) ($id) is not locked out - nothing to do." -ForegroundColor Green
        Write-ToolboxAudit -Action Unlock -Target $user.SamAccountName -Result Skipped -Detail 'Account was not locked out'
        return [PSCustomObject]@{
            Identity = $user.SamAccountName
            Action   = 'Unlock'
            Result   = 'Skipped'
            Detail   = 'Account was not locked out'
        }
    }

    $target = "$($user.SamAccountName) ($($user.Name))"
    if (-not $PSCmdlet.ShouldProcess($target, 'Unlock Active Directory account')) {
        $declined = 'Declined'
        if ($WhatIfPreference) { $declined = 'WhatIf' }
        Write-Host 'Cancelled - account left locked.' -ForegroundColor Yellow
        Write-ToolboxAudit -Action Unlock -Target $user.SamAccountName -Result $declined -Detail 'ShouldProcess did not approve the unlock'
        return [PSCustomObject]@{
            Identity = $user.SamAccountName
            Action   = 'Unlock'
            Result   = $declined
            Detail   = 'ShouldProcess did not approve the unlock'
        }
    }

    try {
        Unlock-ADAccount -Identity $user.SamAccountName -ErrorAction Stop
        $check = Get-ADUser -Identity $user.SamAccountName -Properties LockedOut -ErrorAction Stop
        if (-not $check.LockedOut) {
            Write-Host "Unlocked $($user.SamAccountName)." -ForegroundColor Green
            Write-ToolboxAudit -Action Unlock -Target $user.SamAccountName -Result Success -Detail 'Account unlocked'
            return [PSCustomObject]@{
                Identity = $user.SamAccountName
                Action   = 'Unlock'
                Result   = 'Success'
                Detail   = 'Account unlocked'
            }
        }

        $detail = 'Unlock command ran but the account still shows locked'
        Write-Host 'Unlock command ran but the account still shows locked - check the DC and try again.' -ForegroundColor Yellow
        Write-ToolboxAudit -Action Unlock -Target $user.SamAccountName -Result Failed -Detail $detail
        return [PSCustomObject]@{
            Identity = $user.SamAccountName
            Action   = 'Unlock'
            Result   = 'Failed'
            Detail   = $detail
        }
    }
    catch {
        Write-Host "Unlock failed: $($_.Exception.Message)" -ForegroundColor Red
        Write-Host 'You may need delegated help desk rights (or equivalent) on this account.' -ForegroundColor Yellow
        Write-ToolboxAudit -Action Unlock -Target $user.SamAccountName -Result Failed -Detail $_.Exception.Message
        return [PSCustomObject]@{
            Identity = $user.SamAccountName
            Action   = 'Unlock'
            Result   = 'Failed'
            Detail   = $_.Exception.Message
        }
    }
}

function Reset-UserPassword {
    <#
    .SYNOPSIS
      Resets an Active Directory user password.

    .DESCRIPTION
      Sets a new password from a SecureString. The password is never
      written to the host, verbose stream, or audit log. The change is
      gated by ShouldProcess, so -WhatIf and -Confirm work, and
      ConfirmImpact High asks for confirmation in an interactive session.

      By default the user must change the password at next logon, matching
      the original menu behaviour. Pass -ChangePasswordAtLogon:$false to
      leave that flag unchanged.

    .PARAMETER Identity
      sAMAccountName of the user. When omitted, the function prompts for it.

    .PARAMETER NewPassword
      The new password as a SecureString. When omitted, the function
      prompts twice with hidden input and requires both entries to match.

    .PARAMETER ChangePasswordAtLogon
      When $true (the default), Set-ADUser -ChangePasswordAtLogon $true
      runs after a successful reset.

    .EXAMPLE
      Reset-UserPassword -Identity jsmith
      Prompts for a new password, asks for confirmation, then resets it.

    .EXAMPLE
      $pw = Read-Host 'New password' -AsSecureString
      Reset-UserPassword -Identity jsmith -NewPassword $pw -WhatIf
      Shows that the password would be reset. Active Directory is not changed.
    #>
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
    [OutputType([pscustomobject])]
    param(
        [Parameter()]
        [string]$Identity,

        [Parameter()]
        [SecureString]$NewPassword,

        [Parameter()]
        [bool]$ChangePasswordAtLogon = $true
    )

    if (-not (Test-ActiveDirectoryReady)) { return $null }

    $id = Read-ToolboxIdentity -Prompt 'Username to reset (sAMAccountName)' -Identity $Identity
    if (-not $id) { return $null }

    try {
        $user = Get-ADUser -Identity $id -ErrorAction Stop -Properties LockedOut
    }
    catch {
        Write-Host "User '$id' not found. $($_.Exception.Message)" -ForegroundColor Red
        Write-ToolboxAudit -Action PasswordReset -Target $id -Result Failed -Detail $_.Exception.Message
        return $null
    }

    Write-Host "Account: $($user.Name) ($id)" -ForegroundColor Cyan

    $password = $NewPassword
    if (-not $PSBoundParameters.ContainsKey('NewPassword')) {
        $password = Read-Host 'New password (input hidden)' -AsSecureString
        if ($null -eq $password -or $password.Length -eq 0) {
            Write-Host 'No password entered - cancelled.' -ForegroundColor Yellow
            Write-ToolboxAudit -Action PasswordReset -Target $user.SamAccountName -Result Skipped -Detail 'No password entered'
            return $null
        }

        $confirmPassword = Read-Host 'Confirm new password (input hidden)' -AsSecureString
        if (-not (Test-SecureStringEqual -Left $password -Right $confirmPassword)) {
            Write-Host 'The two password entries did not match - cancelled.' -ForegroundColor Yellow
            Write-ToolboxAudit -Action PasswordReset -Target $user.SamAccountName -Result Skipped -Detail 'Password confirmation did not match'
            return $null
        }

        $force = Read-Host 'Force a change at next logon? (Y/n)'
        $ChangePasswordAtLogon = ($force -ne 'n')
    }

    if ($null -eq $password -or $password.Length -eq 0) {
        Write-Host 'No password entered - cancelled.' -ForegroundColor Yellow
        Write-ToolboxAudit -Action PasswordReset -Target $user.SamAccountName -Result Skipped -Detail 'No password entered'
        return $null
    }

    $target = "$($user.SamAccountName) ($($user.Name))"
    if (-not $PSCmdlet.ShouldProcess($target, 'Reset Active Directory password')) {
        $declined = 'Declined'
        if ($WhatIfPreference) { $declined = 'WhatIf' }
        Write-Host 'Cancelled - password unchanged.' -ForegroundColor Yellow
        Write-ToolboxAudit -Action PasswordReset -Target $user.SamAccountName -Result $declined -Detail 'ShouldProcess did not approve the reset'
        return [PSCustomObject]@{
            Identity = $user.SamAccountName
            Action   = 'PasswordReset'
            Result   = $declined
            Detail   = 'ShouldProcess did not approve the reset'
        }
    }

    try {
        Set-ADAccountPassword -Identity $user.SamAccountName -Reset -NewPassword $password -ErrorAction Stop
        if ($ChangePasswordAtLogon) {
            Set-ADUser -Identity $user.SamAccountName -ChangePasswordAtLogon $true -ErrorAction Stop
            Write-Host "Password reset for $($user.SamAccountName) - they must change it at next logon." -ForegroundColor Green
        }
        else {
            Write-Host "Password reset for $($user.SamAccountName)." -ForegroundColor Green
        }

        if ($user.LockedOut) {
            Write-Host 'Note: the account is still LOCKED OUT - a reset does not unlock it. Use option 4.' -ForegroundColor Yellow
        }

        $detail = "ChangePasswordAtLogon=$ChangePasswordAtLogon"
        Write-ToolboxAudit -Action PasswordReset -Target $user.SamAccountName -Result Success -Detail $detail
        return [PSCustomObject]@{
            Identity = $user.SamAccountName
            Action   = 'PasswordReset'
            Result   = 'Success'
            Detail   = $detail
        }
    }
    catch {
        Write-Host "Reset failed: $($_.Exception.Message)" -ForegroundColor Red
        Write-Host 'You may need delegated help desk rights (or equivalent) on this account, and the password must meet domain policy.' -ForegroundColor Yellow
        Write-ToolboxAudit -Action PasswordReset -Target $user.SamAccountName -Result Failed -Detail $_.Exception.Message
        return [PSCustomObject]@{
            Identity = $user.SamAccountName
            Action   = 'PasswordReset'
            Result   = 'Failed'
            Detail   = $_.Exception.Message
        }
    }
}

function Find-LockoutSource {
    <#
    .SYNOPSIS
      Searches PDC emulator Security log event 4740 for recent lockouts of one user.

    .PARAMETER Identity
      sAMAccountName of the user. When omitted, the function prompts for it.

    .PARAMETER LookbackDays
      How many days of lockout events to search. Default 7.
    #>
    [CmdletBinding()]
    [OutputType([pscustomobject[]])]
    param(
        [Parameter()]
        [string]$Identity,

        [Parameter()]
        [ValidateRange(1, 90)]
        [int]$LookbackDays = 7
    )

    if (-not (Test-ActiveDirectoryReady)) { return $null }

    $id = Read-ToolboxIdentity -Prompt 'Username that keeps locking (sAMAccountName)' -Identity $Identity
    if (-not $id) { return $null }

    try {
        $pdc = (Get-ADDomain -ErrorAction Stop).PDCEmulator
    }
    catch {
        Write-Host "Could not find the PDC emulator. $($_.Exception.Message)" -ForegroundColor Red
        return $null
    }

    Write-Host "Searching lockout events (4740) on $pdc for the last $LookbackDays days ..."
    Write-Verbose "Querying Security log on $pdc for event 4740 since $((Get-Date).AddDays(-$LookbackDays).ToString('o'))."

    try {
        $rawEvents = @(Get-WinEvent -ComputerName $pdc -ErrorAction Stop -FilterHashtable @{
                LogName   = 'Security'
                Id        = 4740
                StartTime = (Get-Date).AddDays(-$LookbackDays)
            })
        $events = @($rawEvents | Where-Object { $_.Properties[0].Value -eq $id })
    }
    catch {
        $message = $_.Exception.Message
        if ($message -match 'No events were found') {
            $events = @()
        }
        else {
            Write-Host "Could not read lockout events on $pdc. $message" -ForegroundColor Red
            Write-Host 'This lookup needs permission to read the Security log on the PDC emulator (often Event Log Readers or equivalent).' -ForegroundColor Yellow
            return $null
        }
    }

    if ($events.Count -eq 0) {
        Write-Host "No lockout events for '$id' on $pdc in the last $LookbackDays days." -ForegroundColor Yellow
        Write-Host 'Tip: lockouts are logged on the DC that processed them - if it just happened, also check the user''s LastBadAttempt in option 3.' -ForegroundColor Yellow
        return @()
    }

    Write-Host "$($events.Count) lockout event(s) for $id - newest first:" -ForegroundColor Cyan
    $rows = @(
        $events | Select-Object -First 10 | ForEach-Object {
            $caller = 'unknown'
            if ($_.Message -match 'Caller Computer Name:\s*(\S+)') {
                $caller = $Matches[1]
            }
            [PSCustomObject]@{
                When          = $_.TimeCreated
                CallerMachine = $caller
            }
        }
    )
    $rows | Format-Table -AutoSize | Out-Host
    Write-Host 'The caller machine is usually the culprit: a stale saved password in a service,' -ForegroundColor Yellow
    Write-Host 'a mapped drive, a phone with an old Wi-Fi / email password, or a scheduled task.' -ForegroundColor Yellow
    return $rows
}

# ------------------------------------------------------------------- computers
function Get-ComputerStatus {
    <#
    .SYNOPSIS
      Looks up an Active Directory computer and tests whether it answers ping.

    .PARAMETER Identity
      Computer name. When omitted, the function prompts for it.
    #>
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter()]
        [string]$Identity
    )

    if (-not (Test-ActiveDirectoryReady)) { return $null }

    $id = Read-ToolboxIdentity -Prompt 'Computer name' -Identity $Identity
    if (-not $id) { return $null }

    try {
        $computer = Get-ADComputer -Identity $id -ErrorAction Stop -Properties @(
            'OperatingSystem', 'OperatingSystemVersion', 'LastLogonDate',
            'IPv4Address', 'Enabled', 'Description', 'whenCreated')
    }
    catch {
        Write-Host "Computer '$id' not found. $($_.Exception.Message)" -ForegroundColor Red
        Write-Verbose $_.Exception.Message
        return $null
    }

    $reachable = $false
    try {
        $reachable = [bool](Test-Connection -ComputerName $computer.Name -Count 2 -Quiet -ErrorAction Stop)
    }
    catch {
        Write-Verbose "Ping of '$($computer.Name)' failed: $($_.Exception.Message)"
        $reachable = $false
    }

    $status = [PSCustomObject]@{
        Name        = $computer.Name
        Enabled     = $computer.Enabled
        OS          = $computer.OperatingSystem
        OSVersion   = $computer.OperatingSystemVersion
        IPv4        = $computer.IPv4Address
        LastLogon   = $computer.LastLogonDate
        Description = $computer.Description
        Created     = $computer.whenCreated
        Reachable   = $reachable
    }

    $status | Format-List | Out-Host

    if ($reachable) {
        Write-Host 'Reachable on the network right now.' -ForegroundColor Green
    }
    else {
        Write-Host 'Not answering ping right now (off, asleep, or firewalled).' -ForegroundColor Yellow
    }

    return $status
}

function Show-ServiceDeskMenu {
    <#
    .SYNOPSIS
      Draws the numbered menu and runs the matching toolbox function.
    #>
    [CmdletBinding()]
    param()

    $choice = $null
    do {
        try { Clear-Host } catch { Write-Debug 'No interactive console to clear.' }
        Write-Host '============================================' -ForegroundColor DarkCyan
        Write-Host '  SERVICE DESK TOOLBOX - error404loop' -ForegroundColor Cyan
        Write-Host '============================================' -ForegroundColor DarkCyan
        if (-not $script:ADReady) {
            Write-Host '  Note: ActiveDirectory module not loaded - options 3-7 unavailable.' -ForegroundColor Yellow
        }
        Write-Host "  Operator: $($script:ToolboxOperator)" -ForegroundColor DarkGray
        Write-Host "  Audit log: $($script:ToolboxAuditLogPath)" -ForegroundColor DarkGray
        Write-Host ''
        Write-Host '  CONNECTIVITY' -ForegroundColor DarkGray
        Write-Host '  1. Ping / connectivity test'
        Write-Host '  2. Port test'
        Write-Host ''
        Write-Host '  USER ACCOUNTS' -ForegroundColor DarkGray
        Write-Host '  3. User lookup (locked out? password status?)'
        Write-Host '  4. Unlock a user account'
        Write-Host '  5. Reset a user password'
        Write-Host '  6. Find lockout source'
        Write-Host ''
        Write-Host '  COMPUTERS' -ForegroundColor DarkGray
        Write-Host '  7. Computer lookup'
        Write-Host ''
        Write-Host '  0. Exit'
        Write-Host ''
        $choice = Read-Host 'Select an option'

        switch ($choice) {
            '1' { Invoke-PingTest;    Wait-Menu }
            '2' { Test-Port;          Wait-Menu }
            '3' { Get-UserStatus;     Wait-Menu }
            '4' { Unlock-User;        Wait-Menu }
            '5' { Reset-UserPassword; Wait-Menu }
            '6' { Find-LockoutSource; Wait-Menu }
            '7' { Get-ComputerStatus; Wait-Menu }
            '0' { Write-Host 'Bye.' -ForegroundColor Cyan }
            default {
                Write-Host "'$choice' is not on the menu - pick 0-7." -ForegroundColor Yellow
                Wait-Menu
            }
        }
    } while ($choice -ne '0')
}

Initialize-Toolbox -RequestedAuditLogPath $AuditLogPath

if (-not $script:DotSourced) {
    Show-ServiceDeskMenu
}
