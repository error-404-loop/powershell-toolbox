# Get-InactiveGuestAudit.ps1
# Source: PnP Script Samples — "Delete inactive Guest User" (aad-inactive-guest-delete)
# https://pnp.github.io/script-samples/samples/aad-inactive-guest-delete/
# Community sample provided "as is" by its author via the PnP Script Samples gallery (MIT).
# Added to powershell-toolbox 2026-12-23. Runs in REPORT ONLY mode by default:
# deletion only happens if $Config.ExecuteDeletion is deliberately set to $true — leave it $false.
#requires -Modules Microsoft.Graph.Users

<#
.SYNOPSIS
    Identifies inactive Microsoft Entra ID guest accounts and optionally deletes them.

.DESCRIPTION
    This script:
      - Retrieves all guest accounts
      - Determines inactivity using lastSuccessfulSignInDateTime
      - Handles guests who have never successfully signed in
      - Produces an audit CSV report
      - Runs in REPORT-ONLY mode by default
      - Supports exclusions
      - Includes error handling and execution logging
      - Supports optional deletion after review

    IMPORTANT:
      Deletion is disabled by default.
      Set $Config.ExecuteDeletion = $true only after appropriate PROD approval.

.NOTES
    Recommended permissions:
      - User.Read.All
      - AuditLog.Read.All

    Deletion additionally requires appropriate write/delete permissions.
#>

# ============================================================
# CONFIGURATION
# ============================================================

$Config = @{
    # Number of days after which a guest is considered inactive
    InactiveDays = 90

    # If a guest has never successfully signed in,
    # use CreatedDateTime to determine inactivity
    IncludeNeverUsedGuests = $true

    # Safety control:
    # FALSE = report only
    # TRUE  = perform deletion
    ExecuteDeletion = $false

    # Output locations
    ReportPath = "C:\Temp\GuestAccountAudit"
    LogPath    = "C:\Temp\GuestAccountAudit\GuestAccountAudit.log"

    # Optional exclusions
    ExcludedUserPrincipalNames = @(
        # "important.external.user@external.com"
    )

    # Optional excluded domains
    ExcludedDomains = @(
        # "trustedpartner.com"
    )
}

# ============================================================
# INITIALISE
# ============================================================

$ErrorActionPreference = "Stop"

$ExecutionStart = Get-Date
$CalcDate = $ExecutionStart.AddDays(-$Config.InactiveDays)

# Ensure output directory exists
if (-not (Test-Path -Path $Config.ReportPath)) {
    New-Item -Path $Config.ReportPath -ItemType Directory -Force | Out-Null
}

# ============================================================
# LOGGING FUNCTION
# ============================================================

function Write-Log {
    param (
        [Parameter(Mandatory)]
        [string]$Message,

        [ValidateSet("INFO", "WARNING", "ERROR")]
        [string]$Level = "INFO"
    )

    $Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $LogEntry = "$Timestamp [$Level] $Message"

    Write-Host $LogEntry

    Add-Content -Path $Config.LogPath -Value $LogEntry
}

# ============================================================
# START
# ============================================================

Write-Log "============================================================"
Write-Log "Guest account inactivity audit started"
Write-Log "Execution mode: $(if ($Config.ExecuteDeletion) { 'DELETE' } else { 'REPORT ONLY' })"
Write-Log "Inactivity threshold: $($Config.InactiveDays) days"
Write-Log "Cut-off date: $($CalcDate.ToString('yyyy-MM-dd HH:mm:ss'))"
Write-Log "============================================================"

# ============================================================
# CONNECT TO MICROSOFT GRAPH
# ============================================================

try {

    Write-Log "Connecting to Microsoft Graph..."

    Connect-MgGraph `
        -Scopes "User.Read.All", "AuditLog.Read.All" `
        -NoWelcome

    Write-Log "Successfully connected to Microsoft Graph."

}
catch {

    Write-Log "Failed to connect to Microsoft Graph: $($_.Exception.Message)" "ERROR"
    throw
}

# ============================================================
# RETRIEVE GUEST USERS
# ============================================================

try {

    Write-Log "Retrieving guest accounts..."

    $GuestUsers = Get-MgUser `
        -Filter "userType eq 'Guest'" `
        -All `
        -Property Id,
                   DisplayName,
                   Mail,
                   UserPrincipalName,
                   UserType,
                   CreatedDateTime,
                   AccountEnabled,
                   SignInActivity

    Write-Log "Guest accounts retrieved: $($GuestUsers.Count)"

}
catch {

    Write-Log "Failed to retrieve guest accounts: $($_.Exception.Message)" "ERROR"

    Disconnect-MgGraph | Out-Null
    throw
}

# ============================================================
# IDENTIFY INACTIVE USERS
# ============================================================

$InactiveUsers = [System.Collections.Generic.List[object]]::new()

$ExcludedUsers = 0
$ActiveUsers = 0
$NeverUsedUsers = 0

foreach ($User in $GuestUsers) {

    $UPN = $User.UserPrincipalName
    $Domain = if ($UPN -and $UPN.Contains("@")) {
        $UPN.Split("@")[1].ToLower()
    }
    else {
        ""
    }

    # --------------------------------------------------------
    # EXCLUSIONS
    # --------------------------------------------------------

    if ($Config.ExcludedUserPrincipalNames -contains $UPN) {

        $ExcludedUsers++

        Write-Log "Excluded user: $UPN"

        continue
    }

    if ($Domain -and ($Config.ExcludedDomains -contains $Domain)) {

        $ExcludedUsers++

        Write-Log "Excluded domain user: $UPN"

        continue
    }

    # --------------------------------------------------------
    # DETERMINE LAST SUCCESSFUL ACTIVITY
    # --------------------------------------------------------

    $LastSuccessfulSignIn = $null

    if ($User.SignInActivity) {

        $LastSuccessfulSignIn =
            $User.SignInActivity.LastSuccessfulSignInDateTime
    }

    $ActivityDate = $null
    $ActivitySource = $null
    $IsInactive = $false

    # --------------------------------------------------------
    # USER HAS SUCCESSFUL SIGN-IN HISTORY
    # --------------------------------------------------------

    if ($LastSuccessfulSignIn) {

        $ActivityDate = [DateTime]$LastSuccessfulSignIn
        $ActivitySource = "LastSuccessfulSignInDateTime"

        if ($ActivityDate -lt $CalcDate) {

            $IsInactive = $true
        }
        else {

            $ActiveUsers++
        }
    }

    # --------------------------------------------------------
    # USER HAS NEVER SUCCESSFULLY SIGNED IN
    # --------------------------------------------------------

    elseif ($Config.IncludeNeverUsedGuests) {

        if ($User.CreatedDateTime) {

            $ActivityDate = [DateTime]$User.CreatedDateTime
            $ActivitySource = "CreatedDateTime - Never Successfully Signed In"

            if ($ActivityDate -lt $CalcDate) {

                $IsInactive = $true
                $NeverUsedUsers++
            }
        }
    }

    # --------------------------------------------------------
    # ADD INACTIVE USER TO REPORT
    # --------------------------------------------------------

    if ($IsInactive) {

        $DaysInactive = [math]::Floor(
            ($ExecutionStart - $ActivityDate).TotalDays
        )

        $InactiveUsers.Add(
            [PSCustomObject]@{
                Id                         = $User.Id
                DisplayName                = $User.DisplayName
                UserPrincipalName          = $User.UserPrincipalName
                Mail                       = $User.Mail
                AccountEnabled             = $User.AccountEnabled
                CreatedDateTime            = $User.CreatedDateTime
                LastSuccessfulSignIn      = $LastSuccessfulSignIn
                ActivityDateUsed           = $ActivityDate
                ActivitySource             = $ActivitySource
                DaysInactive               = $DaysInactive
                InactivityThresholdDays   = $Config.InactiveDays
                RecommendedAction          = "Review"
                DeletionAttempted          = $false
                DeletionSuccessful         = $false
                Error                      = $null
            }
        )
    }
}

# ============================================================
# SUMMARY
# ============================================================

Write-Log "Guest accounts assessed: $($GuestUsers.Count)"
Write-Log "Active accounts: $ActiveUsers"
Write-Log "Excluded accounts: $ExcludedUsers"
Write-Log "Never-used inactive accounts: $NeverUsedUsers"
Write-Log "Inactive accounts identified: $($InactiveUsers.Count)"

# ============================================================
# EXPORT REPORT
# ============================================================

$ReportTimestamp = Get-Date -Format "yyyyMMdd_HHmmss"

$ReportPath = Join-Path `
    $Config.ReportPath `
    "GuestAccountAudit_$ReportTimestamp.csv"

try {

    if ($InactiveUsers.Count -gt 0) {

        $InactiveUsers |
            Export-Csv `
                -Path $ReportPath `
                -NoTypeInformation `
                -Encoding UTF8

        Write-Log "Audit report created: $ReportPath"
    }
    else {

        Write-Log "No inactive guest accounts identified."

        # Still create a report so that every execution
        # has an auditable output.
        $InactiveUsers |
            Export-Csv `
                -Path $ReportPath `
                -NoTypeInformation `
                -Encoding UTF8

        Write-Log "Empty audit report created: $ReportPath"
    }

}
catch {

    Write-Log "Failed to create audit report: $($_.Exception.Message)" "ERROR"
}

# ============================================================
# DELETE USERS
# ============================================================

if ($Config.ExecuteDeletion -and $InactiveUsers.Count -gt 0) {

    Write-Log "============================================================"
    Write-Log "DELETION MODE ENABLED"
    Write-Log "Inactive users scheduled for deletion: $($InactiveUsers.Count)"
    Write-Log "============================================================"

    foreach ($InactiveUser in $InactiveUsers) {

        try {

            Write-Log "Attempting deletion: $($InactiveUser.UserPrincipalName)"

            $InactiveUser.DeletionAttempted = $true

            Remove-MgUser `
                -UserId $InactiveUser.Id `
                -Confirm:$false `
                -ErrorAction Stop

            $InactiveUser.DeletionSuccessful = $true
            $InactiveUser.RecommendedAction = "Deleted"

            Write-Log "Successfully deleted: $($InactiveUser.UserPrincipalName)"

        }
        catch {

            $InactiveUser.DeletionSuccessful = $false
            $InactiveUser.RecommendedAction = "Deletion Failed"
            $InactiveUser.Error = $_.Exception.Message

            Write-Log `
                "Failed to delete $($InactiveUser.UserPrincipalName): $($_.Exception.Message)" `
                "ERROR"
        }
    }

    # Re-export report with deletion results
    try {

        $InactiveUsers |
            Export-Csv `
                -Path $ReportPath `
                -NoTypeInformation `
                -Encoding UTF8

        Write-Log "Final deletion audit report updated."

    }
    catch {

        Write-Log "Failed to update final audit report: $($_.Exception.Message)" "ERROR"
    }
}
else {

    if ($InactiveUsers.Count -gt 0) {

        Write-Log "REPORT ONLY mode enabled."
        Write-Log "No accounts were deleted."
        Write-Log "Review the audit report before any remediation."
    }
}

# ============================================================
# DISCONNECT
# ============================================================

try {

    Disconnect-MgGraph | Out-Null

    Write-Log "Disconnected from Microsoft Graph."

}
catch {

    Write-Log "Unable to disconnect cleanly from Microsoft Graph." "WARNING"
}

# ============================================================
# FINAL SUMMARY
# ============================================================

$ExecutionEnd = Get-Date
$Duration = $ExecutionEnd - $ExecutionStart

Write-Log "============================================================"
Write-Log "Guest account inactivity audit completed"
Write-Log "Execution duration: $($Duration.ToString())"
Write-Log "Inactive accounts identified: $($InactiveUsers.Count)"
Write-Log "Report: $ReportPath"
Write-Log "============================================================"

