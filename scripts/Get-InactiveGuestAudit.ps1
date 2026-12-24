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

function Write-AuditLog {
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

Write-AuditLog "============================================================"
Write-AuditLog "Guest account inactivity audit started"
Write-AuditLog "Execution mode: $(if ($Config.ExecuteDeletion) { 'DELETE' } else { 'REPORT ONLY' })"
Write-AuditLog "Inactivity threshold: $($Config.InactiveDays) days"
Write-AuditLog "Cut-off date: $($CalcDate.ToString('yyyy-MM-dd HH:mm:ss'))"
Write-AuditLog "============================================================"

# ============================================================
# CONNECT TO MICROSOFT GRAPH
# ============================================================

try {

    Write-AuditLog "Connecting to Microsoft Graph..."

    Connect-MgGraph `
        -Scopes "User.Read.All", "AuditLog.Read.All" `
        -NoWelcome

    Write-AuditLog "Successfully connected to Microsoft Graph."

}
catch {

    Write-AuditLog "Failed to connect to Microsoft Graph: $($_.Exception.Message)" "ERROR"
    throw
}

# ============================================================
# RETRIEVE GUEST USERS
# ============================================================

try {

    Write-AuditLog "Retrieving guest accounts..."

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

    Write-AuditLog "Guest accounts retrieved: $($GuestUsers.Count)"

}
catch {

    Write-AuditLog "Failed to retrieve guest accounts: $($_.Exception.Message)" "ERROR"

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

        Write-AuditLog "Excluded user: $UPN"

        continue
    }

    if ($Domain -and ($Config.ExcludedDomains -contains $Domain)) {

        $ExcludedUsers++

        Write-AuditLog "Excluded domain user: $UPN"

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

Write-AuditLog "Guest accounts assessed: $($GuestUsers.Count)"
Write-AuditLog "Active accounts: $ActiveUsers"
Write-AuditLog "Excluded accounts: $ExcludedUsers"
Write-AuditLog "Never-used inactive accounts: $NeverUsedUsers"
Write-AuditLog "Inactive accounts identified: $($InactiveUsers.Count)"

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

        Write-AuditLog "Audit report created: $ReportPath"
    }
    else {

        Write-AuditLog "No inactive guest accounts identified."

        # Still create a report so that every execution
        # has an auditable output.
        $InactiveUsers |
            Export-Csv `
                -Path $ReportPath `
                -NoTypeInformation `
                -Encoding UTF8

        Write-AuditLog "Empty audit report created: $ReportPath"
    }

}
catch {

    Write-AuditLog "Failed to create audit report: $($_.Exception.Message)" "ERROR"
}

# ============================================================
# DELETE USERS
# ============================================================

if ($Config.ExecuteDeletion -and $InactiveUsers.Count -gt 0) {

    Write-AuditLog "============================================================"
    Write-AuditLog "DELETION MODE ENABLED"
    Write-AuditLog "Inactive users scheduled for deletion: $($InactiveUsers.Count)"
    Write-AuditLog "============================================================"

    foreach ($InactiveUser in $InactiveUsers) {

        try {

            Write-AuditLog "Attempting deletion: $($InactiveUser.UserPrincipalName)"

            $InactiveUser.DeletionAttempted = $true

            Remove-MgUser `
                -UserId $InactiveUser.Id `
                -Confirm:$false `
                -ErrorAction Stop

            $InactiveUser.DeletionSuccessful = $true
            $InactiveUser.RecommendedAction = "Deleted"

            Write-AuditLog "Successfully deleted: $($InactiveUser.UserPrincipalName)"

        }
        catch {

            $InactiveUser.DeletionSuccessful = $false
            $InactiveUser.RecommendedAction = "Deletion Failed"
            $InactiveUser.Error = $_.Exception.Message

            Write-AuditLog `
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

        Write-AuditLog "Final deletion audit report updated."

    }
    catch {

        Write-AuditLog "Failed to update final audit report: $($_.Exception.Message)" "ERROR"
    }
}
else {

    if ($InactiveUsers.Count -gt 0) {

        Write-AuditLog "REPORT ONLY mode enabled."
        Write-AuditLog "No accounts were deleted."
        Write-AuditLog "Review the audit report before any remediation."
    }
}

# ============================================================
# DISCONNECT
# ============================================================

try {

    Disconnect-MgGraph | Out-Null

    Write-AuditLog "Disconnected from Microsoft Graph."

}
catch {

    Write-AuditLog "Unable to disconnect cleanly from Microsoft Graph." "WARNING"
}

# ============================================================
# FINAL SUMMARY
# ============================================================

$ExecutionEnd = Get-Date
$Duration = $ExecutionEnd - $ExecutionStart

Write-AuditLog "============================================================"
Write-AuditLog "Guest account inactivity audit completed"
Write-AuditLog "Execution duration: $($Duration.ToString())"
Write-AuditLog "Inactive accounts identified: $($InactiveUsers.Count)"
Write-AuditLog "Report: $ReportPath"
Write-AuditLog "============================================================"

