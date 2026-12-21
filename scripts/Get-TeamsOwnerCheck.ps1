<#
.SYNOPSIS
  Finds Microsoft 365 groups and Teams with fewer than two owners.
.DESCRIPTION
  Checks every unified (Microsoft 365) group - which includes every
  Team - and lists the ones with zero or one owner. A group with a
  single owner is one departure away from being orphaned with nobody
  able to manage membership. Read-only.
  Requires the Microsoft Graph PowerShell SDK (Microsoft.Graph) and an
  existing connection - run first:
    Connect-MgGraph -Scopes "Group.Read.All","Directory.Read.All"
.PARAMETER CsvPath
  Path for the CSV export. Defaults to .\TeamsOwnerCheck.csv.
  Pass an empty string to skip the export.
.EXAMPLE
  .\Get-TeamsOwnerCheck.ps1
#>
[CmdletBinding()]
param(
    [string]$CsvPath = ".\TeamsOwnerCheck.csv"
)

$groups = Get-MgGroup -All -Filter "groupTypes/any(c:c eq 'Unified')" `
    -Property DisplayName, Id, Visibility

$report = foreach ($group in $groups) {
    $owners = Get-MgGroupOwner -GroupId $group.Id -All
    if ($owners.Count -lt 2) {
        [PSCustomObject]@{
            Group      = $group.DisplayName
            Visibility = $group.Visibility
            OwnerCount = $owners.Count
            Owners     = ($owners.AdditionalProperties.displayName -join '; ')
        }
    }
}
$report = $report | Sort-Object OwnerCount, Group

if ($CsvPath -and $report) {
    $report | Export-Csv -Path $CsvPath -NoTypeInformation
    Write-Host "Exported $($report.Count) groups with fewer than 2 owners to $CsvPath" -ForegroundColor Green
}

$report
