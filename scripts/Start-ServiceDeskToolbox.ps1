<#
.SYNOPSIS
  Menu-driven service desk toolbox: pick a number, run a diagnostic.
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
  machine. Options 1-2 work anywhere. Options 4 and 5 are the only ones
  that change anything, and both ask for confirmation first.
.EXAMPLE
  .\Start-ServiceDeskToolbox.ps1
.NOTES
  Part of the error404loop powershell-toolbox. Works in Windows
  PowerShell 5.1 and PowerShell 7.
#>

$script:ADReady = $false
if (Get-Module -ListAvailable -Name ActiveDirectory) {
    try {
        Import-Module ActiveDirectory -ErrorAction Stop
        $script:ADReady = $true
    } catch {
        $script:ADReady = $false
    }
}

function Wait-Menu {
    Write-Host ''
    Read-Host 'Press Enter to return to the menu' | Out-Null
}

function Test-NeedsAD {
    if (-not $script:ADReady) {
        Write-Host 'This option needs the ActiveDirectory module (RSAT) - not found on this machine.' -ForegroundColor Yellow
        return $true
    }
    return $false
}

# ---------------------------------------------------------------- connectivity
function Invoke-PingTest {
    $target = Read-Host 'Hostname or IP to ping'
    if (-not $target) { return }

    try {
        $dns = Resolve-DnsName -Name $target -Type A -ErrorAction Stop |
            Select-Object -First 1
        Write-Host "DNS: $target -> $($dns.IPAddress)" -ForegroundColor Cyan
    } catch {
        Write-Host "DNS: could not resolve '$target' (pinging the name anyway)" -ForegroundColor Yellow
    }

    $sent = 4
    $replies = @(Test-Connection -ComputerName $target -Count $sent -ErrorAction SilentlyContinue)
    if ($replies.Count -gt 0) {
        Write-Host "UP   - $($replies.Count) of $sent replies from $target" -ForegroundColor Green
    } else {
        Write-Host "DOWN - no replies from $target" -ForegroundColor Red
    }
}

function Test-Port {
    $target = Read-Host 'Hostname or IP'
    if (-not $target) { return }
    $portText = Read-Host 'Port (common: 80 web, 443 https, 3389 RDP, 5985 WinRM)'
    $port = 0
    if (-not [int]::TryParse($portText, [ref]$port) -or $port -lt 1 -or $port -gt 65535) {
        Write-Host "'$portText' is not a valid port number." -ForegroundColor Red
        return
    }

    Write-Host "Testing $target port $port ..."
    $result = Test-NetConnection -ComputerName $target -Port $port -WarningAction SilentlyContinue
    if ($result.TcpTestSucceeded) {
        Write-Host "OPEN   - $target`:$port accepted a connection from $($result.SourceAddress.IPAddress)" -ForegroundColor Green
    } else {
        Write-Host "CLOSED - $target`:$port did not accept a connection (host down, service down, or firewalled)" -ForegroundColor Red
    }
}

# --------------------------------------------------------------- user accounts
function Get-UserStatus {
    if (Test-NeedsAD) { return }
    $id = Read-Host 'Username (sAMAccountName)'
    if (-not $id) { return }

    try {
        $u = Get-ADUser -Identity $id -ErrorAction Stop -Properties @(
            'Enabled','LockedOut','PasswordLastSet','PasswordNeverExpires',
            'PasswordExpired','BadLogonCount','LastBadPasswordAttempt',
            'LastLogonDate','AccountExpirationDate','Title','Department',
            'EmailAddress','Manager','whenCreated')
    } catch {
        Write-Host "User '$id' not found. $($_.Exception.Message)" -ForegroundColor Red
        return
    }

    $expires = 'Unknown'
    if ($u.PasswordNeverExpires) {
        $expires = 'Never (PasswordNeverExpires set)'
    } elseif ($u.PasswordLastSet) {
        try {
            $policy = Get-ADDefaultDomainPasswordPolicy -ErrorAction Stop
            $expires = ($u.PasswordLastSet + $policy.MaxPasswordAge).ToString('g')
        } catch {
            $expires = 'Unknown (could not read domain password policy)'
        }
    }

    [PSCustomObject]@{
        Name            = $u.Name
        Username        = $u.SamAccountName
        Enabled         = $u.Enabled
        LockedOut       = $u.LockedOut
        Title           = $u.Title
        Department      = $u.Department
        Email           = $u.EmailAddress
        PasswordLastSet = $u.PasswordLastSet
        PasswordExpires = $expires
        PasswordExpired = $u.PasswordExpired
        BadLogonCount   = $u.BadLogonCount
        LastBadAttempt  = $u.LastBadPasswordAttempt
        LastLogon       = $u.LastLogonDate
        AccountExpires  = $u.AccountExpirationDate
        Created         = $u.whenCreated
    } | Format-List

    if ($u.LockedOut) {
        Write-Host '>> ACCOUNT IS LOCKED OUT - option 4 unlocks it, option 6 finds out why.' -ForegroundColor Red
    }
    if (-not $u.Enabled) {
        Write-Host '>> Account is DISABLED.' -ForegroundColor Yellow
    }
    if ($u.PasswordExpired) {
        Write-Host '>> Password is EXPIRED - option 5 resets it.' -ForegroundColor Yellow
    }
}

function Unlock-User {
    if (Test-NeedsAD) { return }
    $id = Read-Host 'Username to unlock (sAMAccountName)'
    if (-not $id) { return }

    try {
        $u = Get-ADUser -Identity $id -ErrorAction Stop -Properties LockedOut
    } catch {
        Write-Host "User '$id' not found. $($_.Exception.Message)" -ForegroundColor Red
        return
    }

    if (-not $u.LockedOut) {
        Write-Host "$($u.Name) ($id) is not locked out - nothing to do." -ForegroundColor Green
        return
    }

    $answer = Read-Host "Unlock $($u.Name) ($id)? (y/n)"
    if ($answer -ne 'y') {
        Write-Host 'Cancelled - account left locked.' -ForegroundColor Yellow
        return
    }

    try {
        Unlock-ADAccount -Identity $id -ErrorAction Stop
        $check = Get-ADUser -Identity $id -Properties LockedOut
        if (-not $check.LockedOut) {
            Write-Host "Unlocked $id." -ForegroundColor Green
        } else {
            Write-Host 'Unlock command ran but the account still shows locked - check the DC and try again.' -ForegroundColor Yellow
        }
    } catch {
        Write-Host "Unlock failed: $($_.Exception.Message)" -ForegroundColor Red
    }
}

function Reset-UserPassword {
    if (Test-NeedsAD) { return }
    $id = Read-Host 'Username to reset (sAMAccountName)'
    if (-not $id) { return }

    try {
        $u = Get-ADUser -Identity $id -ErrorAction Stop -Properties LockedOut
    } catch {
        Write-Host "User '$id' not found. $($_.Exception.Message)" -ForegroundColor Red
        return
    }

    Write-Host "Account: $($u.Name) ($id)" -ForegroundColor Cyan
    $newPassword = Read-Host 'New password (input hidden)' -AsSecureString
    if ($newPassword.Length -eq 0) {
        Write-Host 'No password entered - cancelled.' -ForegroundColor Yellow
        return
    }

    $force = Read-Host 'Force a change at next logon? (Y/n)'
    $answer = Read-Host "Reset the password for $($u.Name) ($id)? (y/n)"
    if ($answer -ne 'y') {
        Write-Host 'Cancelled - password unchanged.' -ForegroundColor Yellow
        return
    }

    try {
        Set-ADAccountPassword -Identity $id -Reset -NewPassword $newPassword -ErrorAction Stop
        if ($force -ne 'n') {
            Set-ADUser -Identity $id -ChangePasswordAtLogon $true -ErrorAction Stop
            Write-Host "Password reset for $id - they must change it at next logon." -ForegroundColor Green
        } else {
            Write-Host "Password reset for $id." -ForegroundColor Green
        }
        if ($u.LockedOut) {
            Write-Host 'Note: the account is still LOCKED OUT - a reset does not unlock it. Use option 4.' -ForegroundColor Yellow
        }
    } catch {
        Write-Host "Reset failed: $($_.Exception.Message)" -ForegroundColor Red
    }
}

function Find-LockoutSource {
    if (Test-NeedsAD) { return }
    $id = Read-Host 'Username that keeps locking (sAMAccountName)'
    if (-not $id) { return }

    try {
        $pdc = (Get-ADDomain -ErrorAction Stop).PDCEmulator
    } catch {
        Write-Host "Could not find the PDC emulator. $($_.Exception.Message)" -ForegroundColor Red
        return
    }

    Write-Host "Searching lockout events (4740) on $pdc for the last 7 days ..."
    try {
        $events = @(Get-WinEvent -ComputerName $pdc -ErrorAction Stop -FilterHashtable @{
            LogName   = 'Security'
            Id        = 4740
            StartTime = (Get-Date).AddDays(-7)
        } | Where-Object { $_.Properties[0].Value -eq $id })
    } catch {
        $events = @()
    }

    if ($events.Count -eq 0) {
        Write-Host "No lockout events for '$id' on $pdc in the last 7 days." -ForegroundColor Yellow
        Write-Host 'Tip: lockouts are logged on the DC that processed them - if it just happened, also check the user''s LastBadAttempt in option 3.' -ForegroundColor Yellow
        return
    }

    Write-Host "$($events.Count) lockout event(s) for $id - newest first:" -ForegroundColor Cyan
    $events | Select-Object -First 10 | ForEach-Object {
        $caller = 'unknown'
        if ($_.Message -match 'Caller Computer Name:\s*(\S+)') {
            $caller = $Matches[1]
        }
        [PSCustomObject]@{
            When          = $_.TimeCreated
            CallerMachine = $caller
        }
    } | Format-Table -AutoSize
    Write-Host 'The caller machine is usually the culprit: a stale saved password in a service,' -ForegroundColor Yellow
    Write-Host 'a mapped drive, a phone with an old Wi-Fi / email password, or a scheduled task.' -ForegroundColor Yellow
}

# ------------------------------------------------------------------- computers
function Get-ComputerStatus {
    if (Test-NeedsAD) { return }
    $id = Read-Host 'Computer name'
    if (-not $id) { return }

    try {
        $c = Get-ADComputer -Identity $id -ErrorAction Stop -Properties @(
            'OperatingSystem','OperatingSystemVersion','LastLogonDate',
            'IPv4Address','Enabled','Description','whenCreated')
    } catch {
        Write-Host "Computer '$id' not found. $($_.Exception.Message)" -ForegroundColor Red
        return
    }

    [PSCustomObject]@{
        Name        = $c.Name
        Enabled     = $c.Enabled
        OS          = $c.OperatingSystem
        OSVersion   = $c.OperatingSystemVersion
        IPv4        = $c.IPv4Address
        LastLogon   = $c.LastLogonDate
        Description = $c.Description
        Created     = $c.whenCreated
    } | Format-List

    $ping = Test-Connection -ComputerName $c.Name -Count 2 -Quiet -ErrorAction SilentlyContinue
    if ($ping) {
        Write-Host 'Reachable on the network right now.' -ForegroundColor Green
    } else {
        Write-Host 'Not answering ping right now (off, asleep, or firewalled).' -ForegroundColor Yellow
    }
}

# ------------------------------------------------------------------------ menu
do {
    try { Clear-Host } catch { Write-Debug 'No interactive console to clear.' }
    Write-Host '============================================' -ForegroundColor DarkCyan
    Write-Host '  SERVICE DESK TOOLBOX - error404loop' -ForegroundColor Cyan
    Write-Host '============================================' -ForegroundColor DarkCyan
    if (-not $script:ADReady) {
        Write-Host '  Note: ActiveDirectory module not loaded - options 3-7 unavailable.' -ForegroundColor Yellow
    }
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
