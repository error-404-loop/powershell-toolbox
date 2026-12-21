<#
.SYNOPSIS
  Microsoft 365 license report: per-SKU assigned vs available, plus
  which user holds what.
.DESCRIPTION
  Uses Microsoft Graph to list every subscribed SKU with purchased,
  consumed and still-available units, then lists each licensed user
  and the SKUs assigned to them. This is the fastest way to answer
  "what exactly is that add-on license and how many do we have?" -
  and to spot paid licenses sitting on disabled or departed users.
  Read-only.
  Requires the Microsoft Graph PowerShell SDK (Microsoft.Graph) and an
  existing connection - run first:
    Connect-MgGraph -Scopes "Organization.Read.All","User.Read.All","LicenseAssignment.Read.All"
.PARAMETER SkuCsvPath
  Path for the per-SKU summary CSV. Defaults to .\LicenseSummary.csv.
.PARAMETER UserCsvPath
  Path for the per-user license CSV. Defaults to .\UserLicenses.csv.
  Pass an empty string to either to skip that export.
.EXAMPLE
  .\Get-LicenseReport.ps1
#>
[CmdletBinding()]
param(
    [string]$SkuCsvPath  = ".\LicenseSummary.csv",
    [string]$UserCsvPath = ".\UserLicenses.csv"
)

# Friendly names for the SKUs that matter most here; anything else
# falls back to the raw SkuPartNumber. Extend as needed.
$friendlyNames = @{
    'SPE_GOV_G3'   = 'Microsoft 365 G3 (Government)'
    'SPE_GOV_G5'   = 'Microsoft 365 G5 (Government)'
    'ENTERPRISEPACK_GOV' = 'Office 365 G3 (Government)'
}

$skus = Get-MgSubscribedSku -All
$summary = $skus | ForEach-Object {
    [PSCustomObject]@{
        Sku            = $_.SkuPartNumber
        FriendlyName   = if ($friendlyNames[$_.SkuPartNumber]) { $friendlyNames[$_.SkuPartNumber] } else { $_.SkuPartNumber }
        Purchased      = $_.PrepaidUnits.Enabled
        Assigned       = $_.ConsumedUnits
        Available      = $_.PrepaidUnits.Enabled - $_.ConsumedUnits
    }
} | Sort-Object Sku

$skuLookup = @{}
foreach ($sku in $skus) { $skuLookup[$sku.SkuId] = $sku.SkuPartNumber }

$userLicenses = Get-MgUser -All -Property DisplayName, UserPrincipalName, AccountEnabled, AssignedLicenses |
    Where-Object { $_.AssignedLicenses.Count -gt 0 } |
    ForEach-Object {
        $user = $_
        foreach ($license in $user.AssignedLicenses) {
            [PSCustomObject]@{
                DisplayName       = $user.DisplayName
                UserPrincipalName = $user.UserPrincipalName
                AccountEnabled    = $user.AccountEnabled
                Sku               = $skuLookup[$license.SkuId]
            }
        }
    } | Sort-Object DisplayName, Sku

if ($SkuCsvPath) {
    $summary | Export-Csv -Path $SkuCsvPath -NoTypeInformation
    Write-Host "SKU summary exported to $SkuCsvPath" -ForegroundColor Green
}
if ($UserCsvPath) {
    $userLicenses | Export-Csv -Path $UserCsvPath -NoTypeInformation
    Write-Host "Per-user licenses exported to $UserCsvPath" -ForegroundColor Green
}

$summary | Format-Table -AutoSize
$userLicenses
