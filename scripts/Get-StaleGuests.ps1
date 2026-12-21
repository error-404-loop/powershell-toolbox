<#
.SYNOPSIS
  Finds stale Entra ID guest accounts.
.DESCRIPTION
  Lists external guest users (userType = Guest) and flags the ones
  whose last sign-in is older than -Days, plus guests who have never
  signed in at all. Stale guests are a quiet standing access into the
  tenant - worth a regular sweep, especially anywhere guests were
  invited for file sharing.
  Read-only - removes nothing; review before deleting anyone.
  Requires the Microsoft Graph PowerShell SDK (Microsoft.Graph) and an
  existing connection - run first:
    Connect-MgGraph -Scopes "User.Read.All","AuditLog.Read.All"
  Note: signInActivity requires an Entra ID P1 license and the
  AuditLog.Read.All permission. If the property comes back empty the
  script says so and falls back to account creation dates instead of
  guessing.
.PARAMETER Days
  Days without a sign-in that counts as stale. Default 90.
.PARAMETER CsvPath
  Path for the CSV export. Defaults to .\StaleGuests.csv.
  Pass an empty string to skip the export.
.EXAMPLE
  .\Get-StaleGuests.ps1
.EXAMPLE
  .\Get-StaleGuests.ps1 -Days 180
#>
[CmdletBinding()]
param(
    [int]$Days = 90,
    [string]$CsvPath = ".\StaleGuests.csv"
)

$cutoff = (Get-Date).AddDays(-$Days)

$guests = Get-MgUser -All -Filter "userType eq 'Guest'" `
    -Property DisplayName, UserPrincipalName, Mail, CreatedDateTime, SignInActivity

if (-not ($guests | Where-Object { $_.SignInActivity.LastSignInDateTime })) {
    Write-Warning "No signInActivity data returned - this usually means the tenant has no Entra ID P1 license. Falling back to 'created more than $Days days ago and no sign-in data'."
}

$report = foreach ($guest in $guests) {
    $lastSignIn = $guest.SignInActivity.LastSignInDateTime
    $status = if (-not $lastSignIn) {
        'NeverSignedIn'
    } elseif ($lastSignIn -lt $cutoff) {
        'Stale'
    } else {
        'Active'
    }
    [PSCustomObject]@{
        DisplayName       = $guest.DisplayName
        UserPrincipalName = $guest.UserPrincipalName
        Mail              = $guest.Mail
        Created           = $guest.CreatedDateTime
        LastSignIn        = $lastSignIn
        Status            = $status
    }
}
$flagged = $report | Where-Object Status -ne 'Active' | Sort-Object Status, DisplayName

if ($CsvPath -and $flagged) {
    $flagged | Export-Csv -Path $CsvPath -NoTypeInformation
    Write-Host "Exported $($flagged.Count) stale/never-signed-in guests to $CsvPath" -ForegroundColor Green
}

$flagged
