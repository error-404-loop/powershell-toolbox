<#
.SYNOPSIS
  Audits the AD Description field for redundant "Last, First" values.
.DESCRIPTION
  Many tenants stamp every user's name into the Description attribute
  as "Surname, GivenName" - a duplicate of data AD already holds.
  This script classifies each enabled user as:
    RedundantPattern - Description exactly equals "Surname, GivenName"
    Empty            - no Description at all
    Exception        - anything else (the interesting ones: real notes,
                       service account purposes, one-off entries)
  It prints the counts, lists every exception in full, and exports ALL
  current values to CSV so the export doubles as a rollback backup
  before anyone cleans the field up. STRICTLY read-only - it never
  modifies an account.
  Requires the ActiveDirectory module (RSAT).
.PARAMETER CsvPath
  Path for the full backup CSV export.
  Defaults to .\DescriptionAudit.csv.
.EXAMPLE
  .\Get-DescriptionAudit.ps1
#>
[CmdletBinding()]
param(
    [string]$CsvPath = ".\DescriptionAudit.csv"
)

Import-Module ActiveDirectory

$audit = Get-ADUser -Filter { Enabled -eq $true } -Properties Description, GivenName, Surname |
    ForEach-Object {
        $classification = if ([string]::IsNullOrWhiteSpace($_.Description)) {
            'Empty'
        } elseif ($_.GivenName -and $_.Surname -and
                  $_.Description -eq "$($_.Surname), $($_.GivenName)") {
            'RedundantPattern'
        } else {
            'Exception'
        }
        [PSCustomObject]@{
            SamAccountName = $_.SamAccountName
            Name           = $_.Name
            Description    = $_.Description
            Classification = $classification
        }
    } | Sort-Object Classification, Name

$audit | Group-Object Classification | Sort-Object Name |
    Select-Object Name, Count | Format-Table -AutoSize

Write-Host "`nExceptions (Description doing something other than repeating the name):" -ForegroundColor Yellow
$exceptions = $audit | Where-Object Classification -eq 'Exception'
$exceptions | Format-Table -AutoSize

if ($CsvPath) {
    $audit | Export-Csv -Path $CsvPath -NoTypeInformation
    Write-Host "Full backup of all current values exported to $CsvPath" -ForegroundColor Green
}
