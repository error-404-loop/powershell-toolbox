<#
.SYNOPSIS
  Reports AD users whose passwords expire within the next N days.
.DESCRIPTION
  Works out each enabled user's password expiry from PasswordLastSet
  plus the domain maximum password age (Get-ADDefaultDomainPasswordPolicy),
  and lists the ones expiring within -DaysAhead days (or already expired).
  Accounts with PasswordNeverExpires are skipped. Run it Monday morning
  and warn people before the help desk calls start. Read-only.
  Requires the ActiveDirectory module (RSAT).
.PARAMETER DaysAhead
  Look-ahead window in days. Default 14.
.PARAMETER CsvPath
  Path for the CSV export. Defaults to .\PasswordExpiryReport.csv.
  Pass an empty string to skip the export.
.EXAMPLE
  .\Get-PasswordExpiryReport.ps1
.EXAMPLE
  .\Get-PasswordExpiryReport.ps1 -DaysAhead 30
#>
[CmdletBinding()]
param(
    [int]$DaysAhead = 14,
    [string]$CsvPath = ".\PasswordExpiryReport.csv"
)

Import-Module ActiveDirectory

$maxAge = (Get-ADDefaultDomainPasswordPolicy).MaxPasswordAge
if (-not $maxAge -or $maxAge -eq [TimeSpan]::Zero) {
    Write-Warning "Domain policy has no maximum password age - passwords do not expire."
    return
}

$deadline = (Get-Date).AddDays($DaysAhead)

$report = Get-ADUser -Filter { Enabled -eq $true -and PasswordNeverExpires -eq $false } `
        -Properties PasswordLastSet, PasswordNeverExpires |
    ForEach-Object {
        $expires = $_.PasswordLastSet + $maxAge
        if ($expires -le $deadline) {
            [PSCustomObject]@{
                Name           = $_.Name
                SamAccountName = $_.SamAccountName
                PasswordLastSet = $_.PasswordLastSet
                ExpiresOn      = $expires
                DaysLeft       = [math]::Floor(($expires - (Get-Date)).TotalDays)
            }
        }
    } | Sort-Object ExpiresOn

if ($CsvPath -and $report) {
    $report | Export-Csv -Path $CsvPath -NoTypeInformation
    Write-Host "Exported $($report.Count) accounts to $CsvPath" -ForegroundColor Green
}

$report
