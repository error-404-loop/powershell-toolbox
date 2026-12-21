<#
.SYNOPSIS
  Finds enabled AD accounts that have not logged on recently.
.DESCRIPTION
  Lists enabled users whose LastLogonDate is older than the -Days
  threshold, including accounts that have never logged on at all
  (LastLogonDate empty). Handy for stale-account cleanup and audits.
  Read-only - disables and deletes nothing.
  Requires the ActiveDirectory module (RSAT).
.PARAMETER Days
  How many days without a logon counts as inactive. Default 90.
.PARAMETER CsvPath
  Path for the CSV export. Defaults to .\InactiveADUsers.csv.
  Pass an empty string to skip the export.
.EXAMPLE
  .\Get-InactiveADUsers.ps1
.EXAMPLE
  .\Get-InactiveADUsers.ps1 -Days 180
#>
[CmdletBinding()]
param(
    [int]$Days = 90,
    [string]$CsvPath = ".\InactiveADUsers.csv"
)

Import-Module ActiveDirectory

$cutoff = (Get-Date).AddDays(-$Days)

$users = Get-ADUser -Filter { Enabled -eq $true } -Properties LastLogonDate, WhenCreated |
    Where-Object { -not $_.LastLogonDate -or $_.LastLogonDate -lt $cutoff } |
    Select-Object Name, SamAccountName,
        @{N='LastLogonDate'; E={ if ($_.LastLogonDate) { $_.LastLogonDate } else { 'Never' } }},
        WhenCreated |
    Sort-Object LastLogonDate

if ($CsvPath -and $users) {
    $users | Export-Csv -Path $CsvPath -NoTypeInformation
    Write-Host "Exported $($users.Count) accounts to $CsvPath" -ForegroundColor Green
}

$users
