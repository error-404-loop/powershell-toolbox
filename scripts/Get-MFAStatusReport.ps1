<#
.SYNOPSIS
  Lists users who have no MFA method registered in Entra ID.
.DESCRIPTION
  Pulls the authentication methods user registration report from
  Microsoft Graph and shows everyone whose account is not registered
  for any MFA method - the list every auditor asks for. Users who are
  MFA-capable or have a default method are filtered out. Read-only.
  Requires the Microsoft Graph PowerShell SDK (Microsoft.Graph) and an
  existing connection with the report permissions - run first:
    Connect-MgGraph -Scopes "AuditLog.Read.All","UserAuthenticationMethod.Read.All","Reports.Read.All"
  Note: the registration details report needs an Entra ID P1 license
  in the tenant.
.PARAMETER CsvPath
  Path for the CSV export. Defaults to .\NoMFARegistered.csv.
  Pass an empty string to skip the export.
.EXAMPLE
  .\Get-MFAStatusReport.ps1
#>
[CmdletBinding()]
param(
    [string]$CsvPath = ".\NoMFARegistered.csv"
)

$details = Get-MgReportAuthenticationMethodUserRegistrationDetail -All

$report = $details |
    Where-Object { -not $_.IsMfaRegistered -and -not $_.IsAdmin } |
    Select-Object UserDisplayName, UserPrincipalName,
        @{N='MfaCapable'; E={$_.IsMfaCapable}},
        @{N='MethodsRegistered'; E={ $_.MethodsRegistered -join '; ' }} |
    Sort-Object UserDisplayName

if ($CsvPath -and $report) {
    $report | Export-Csv -Path $CsvPath -NoTypeInformation
    Write-Host "Exported $($report.Count) users with no MFA registered to $CsvPath" -ForegroundColor Green
}

$report
