<#
.SYNOPSIS
  Audits AD for likely service accounts and the risky flags on them.
.DESCRIPTION
  Flags accounts that look like service accounts by any of three signs:
  PasswordNeverExpires is set, the name matches a common service
  pattern (svc*, service*), or SPNs are registered on the account
  (servicePrincipalName populated). The Flags column shows which
  sign(s) hit, so real service accounts are easy to tell apart from
  ordinary users who just have a never-expires password. The point of
  the audit: every one of these should have a known owner and purpose,
  ideally noted in its Description. Read-only.
  Requires the ActiveDirectory module (RSAT).
.PARAMETER CsvPath
  Path for the CSV export. Defaults to .\ServiceAccountAudit.csv.
  Pass an empty string to skip the export.
.EXAMPLE
  .\Get-ServiceAccountAudit.ps1
#>
[CmdletBinding()]
param(
    [string]$CsvPath = ".\ServiceAccountAudit.csv"
)

Import-Module ActiveDirectory

$report = Get-ADUser -Filter * -Properties PasswordNeverExpires, servicePrincipalName, Description |
    ForEach-Object {
        $flags = @()
        if ($_.PasswordNeverExpires)              { $flags += 'PasswordNeverExpires' }
        if ($_.SamAccountName -match '^(svc|service)') { $flags += 'ServiceNamePattern' }
        if ($_.servicePrincipalName)              { $flags += 'HasSPN' }
        if ($flags) {
            [PSCustomObject]@{
                Name           = $_.Name
                SamAccountName = $_.SamAccountName
                Enabled        = $_.Enabled
                Flags          = $flags -join ', '
                SPNs           = $_.servicePrincipalName -join '; '
                Description    = $_.Description
            }
        }
    } | Sort-Object SamAccountName

if ($CsvPath -and $report) {
    $report | Export-Csv -Path $CsvPath -NoTypeInformation
    Write-Host "Exported $($report.Count) flagged accounts to $CsvPath" -ForegroundColor Green
}

$report
