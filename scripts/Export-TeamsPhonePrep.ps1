<#
.SYNOPSIS
  Exports Microsoft Teams Phone data to CSVs for Teams Phone Builder.
.DESCRIPTION
  Read-only prep export for a Teams Phone rollout. Pulls users who
  are enabled for Enterprise Voice but have no LineURI, unassigned
  PSTN numbers, and E911 emergency locations, then writes CSVs that
  drop straight into Teams Phone Builder:
    https://error404loop.com/teams-phone-builder/
  teams-rollout-prep.csv uses the Bulk Assign headers
  UserPrincipalName, PhoneNumber, PhoneNumberType, LocationId,
  VoiceRoutingPolicy, TeamsCallingPolicy. Account-disabled users
  are left out of that prep file. Fill PhoneNumber (and LocationId
  for Calling Plan) before you paste or upload the file.
  Optional teams-assigned-users.csv lists current assignments for
  audit or Bulk Offboard.
  Uses only Get-* cmdlets from the MicrosoftTeams module after
  connecting. Changes nothing in the tenant.
  Requires the MicrosoftTeams module:
    Install-Module MicrosoftTeams -Scope CurrentUser
.PARAMETER OutputFolder
  Folder for the CSV exports. Created if it does not exist.
  Defaults to .\teams-phone-export.
.PARAMETER DefaultPhoneNumberType
  PhoneNumberType written on every rollout-prep row. CallingPlan,
  OperatorConnect, or DirectRouting. Default CallingPlan.
.PARAMETER IncludeAssignedUsers
  Also export teams-assigned-users.csv with UserPrincipalName,
  PhoneNumber (tel: stripped), VoiceRoutingPolicy, and
  TeamsCallingPolicy for users who already have a LineURI.
.PARAMETER TeamsEnvironmentName
  Optional Teams cloud name passed to Connect-MicrosoftTeams.
  Use TeamsGCCH for GCC High. Omit for commercial or GCC.
.PARAMETER SkipConnect
  Skip Connect-MicrosoftTeams when this session is already
  connected to the MicrosoftTeams module.
.EXAMPLE
  .\Export-TeamsPhonePrep.ps1
.EXAMPLE
  .\Export-TeamsPhonePrep.ps1 -OutputFolder .\teams-phone-export -DefaultPhoneNumberType DirectRouting
.EXAMPLE
  .\Export-TeamsPhonePrep.ps1 -IncludeAssignedUsers -SkipConnect
.EXAMPLE
  .\Export-TeamsPhonePrep.ps1 -TeamsEnvironmentName TeamsGCCH
#>
[CmdletBinding()]
param(
    [string]$OutputFolder = ".\teams-phone-export",

    [ValidateSet('CallingPlan', 'OperatorConnect', 'DirectRouting')]
    [string]$DefaultPhoneNumberType = 'CallingPlan',

    [switch]$IncludeAssignedUsers,

    [string]$TeamsEnvironmentName,

    [switch]$SkipConnect
)

function ConvertTo-PhoneNumber {
    param([string]$Value)

    if ([string]::IsNullOrWhiteSpace($Value)) {
        return ''
    }

    $normalized = $Value.Trim()
    if ($normalized.StartsWith('tel:', [System.StringComparison]::OrdinalIgnoreCase)) {
        $normalized = $normalized.Substring(4)
    }
    return $normalized
}

function ConvertTo-LocationIdText {
    param($Value)

    if ($null -eq $Value) {
        return ''
    }

    $text = [string]$Value
    if ([string]::IsNullOrWhiteSpace($text) -or $text -eq '00000000-0000-0000-0000-000000000000') {
        return ''
    }
    return $text
}

function Export-PrepCsv {
    param(
        [AllowEmptyCollection()]
        [object[]]$Row,
        [Parameter(Mandatory)]
        [string]$Path,
        [Parameter(Mandatory)]
        [string[]]$Header
    )

    $rows = @($Row)
    if ($rows.Count -gt 0) {
        $rows | Select-Object -Property $Header | Export-Csv -Path $Path -NoTypeInformation
    }
    else {
        ($Header -join ',') | Set-Content -Path $Path -Encoding utf8
    }
}

function Get-UnassignedPhoneNumber {
    $pageSize = 1000
    $skip = 0
    $collected = [System.Collections.Generic.List[object]]::new()

    do {
        $page = @(Get-CsPhoneNumberAssignment -PstnAssignmentStatus Unassigned -Skip $skip -Top $pageSize)
        foreach ($item in $page) {
            $collected.Add($item)
        }
        $skip += $pageSize
    } while ($page.Count -eq $pageSize)

    return $collected
}

if (-not (Get-Module -ListAvailable -Name MicrosoftTeams)) {
    throw 'The MicrosoftTeams module is not installed. Install it with: Install-Module MicrosoftTeams -Scope CurrentUser'
}

Import-Module MicrosoftTeams -ErrorAction Stop

if (-not $SkipConnect) {
    $connectParams = @{}
    if ($TeamsEnvironmentName) {
        $connectParams['TeamsEnvironmentName'] = $TeamsEnvironmentName
    }
    Write-Host 'Connecting to Microsoft Teams...' -ForegroundColor Cyan
    Connect-MicrosoftTeams @connectParams | Out-Null
}
elseif ($TeamsEnvironmentName) {
    Write-Warning '-TeamsEnvironmentName is ignored when -SkipConnect is set. Connect to the intended cloud before running this script.'
}

try {
    $tenant = Get-CsTenant -ErrorAction Stop
}
catch {
    throw "Not connected to Microsoft Teams. Run Connect-MicrosoftTeams, or omit -SkipConnect. $($_.Exception.Message)"
}

$tenantName = if ($tenant.DisplayName) { $tenant.DisplayName } else { '<tenant>' }
Write-Host "Connected to tenant: $tenantName" -ForegroundColor Cyan

if (-not (Test-Path -LiteralPath $OutputFolder)) {
    New-Item -ItemType Directory -Path $OutputFolder | Out-Null
}
$OutputFolder = (Resolve-Path -LiteralPath $OutputFolder).Path

Write-Host 'Collecting Enterprise Voice users...' -ForegroundColor Cyan
$voiceUsers = @(Get-CsOnlineUser -Filter { EnterpriseVoiceEnabled -eq $true } -ResultSize Unlimited)

$rolloutPrep = @(
    $voiceUsers |
        Where-Object {
            $_.AccountEnabled -ne $false -and [string]::IsNullOrWhiteSpace($_.LineURI)
        } |
        Sort-Object UserPrincipalName |
        ForEach-Object {
            [PSCustomObject]@{
                UserPrincipalName  = $_.UserPrincipalName
                PhoneNumber        = ''
                PhoneNumberType    = $DefaultPhoneNumberType
                LocationId         = ''
                VoiceRoutingPolicy = ''
                TeamsCallingPolicy = ''
            }
        }
)

Write-Host 'Collecting unassigned phone numbers...' -ForegroundColor Cyan
$unassignedNumbers = @(
    Get-UnassignedPhoneNumber |
        Sort-Object TelephoneNumber |
        ForEach-Object {
            [PSCustomObject]@{
                TelephoneNumber = ConvertTo-PhoneNumber -Value $_.TelephoneNumber
                NumberType      = $_.NumberType
                LocationId      = ConvertTo-LocationIdText -Value $_.LocationId
                City            = $_.City
            }
        }
)

Write-Host 'Collecting emergency locations...' -ForegroundColor Cyan
$locations = @(
    Get-CsOnlineLisLocation |
        Sort-Object Description, City |
        ForEach-Object {
            [PSCustomObject]@{
                Description = $_.Description
                LocationId  = ConvertTo-LocationIdText -Value $_.LocationId
                HouseNumber = $_.HouseNumber
                StreetName  = $_.StreetName
                City        = $_.City
            }
        }
)

$rolloutHeaders = @(
    'UserPrincipalName', 'PhoneNumber', 'PhoneNumberType',
    'LocationId', 'VoiceRoutingPolicy', 'TeamsCallingPolicy'
)
$unassignedHeaders = @('TelephoneNumber', 'NumberType', 'LocationId', 'City')
$locationHeaders = @('Description', 'LocationId', 'HouseNumber', 'StreetName', 'City')
$assignedHeaders = @('UserPrincipalName', 'PhoneNumber', 'VoiceRoutingPolicy', 'TeamsCallingPolicy')

$rolloutPath = Join-Path -Path $OutputFolder -ChildPath 'teams-rollout-prep.csv'
$unassignedPath = Join-Path -Path $OutputFolder -ChildPath 'teams-unassigned-numbers.csv'
$locationPath = Join-Path -Path $OutputFolder -ChildPath 'teams-locations.csv'
$assignedPath = Join-Path -Path $OutputFolder -ChildPath 'teams-assigned-users.csv'

Export-PrepCsv -Row $rolloutPrep -Path $rolloutPath -Header $rolloutHeaders
Export-PrepCsv -Row $unassignedNumbers -Path $unassignedPath -Header $unassignedHeaders
Export-PrepCsv -Row $locations -Path $locationPath -Header $locationHeaders

$assignedUsers = @()
if ($IncludeAssignedUsers) {
    Write-Host 'Collecting users with an assigned LineURI...' -ForegroundColor Cyan
    $assignedByUpn = @{}
    $assignedCandidates = @(
        @(Get-CsOnlineUser -Filter { LineURI -like 'tel:*' } -ResultSize Unlimited) +
        @($voiceUsers | Where-Object { -not [string]::IsNullOrWhiteSpace($_.LineURI) })
    )
    foreach ($user in $assignedCandidates) {
        if ([string]::IsNullOrWhiteSpace($user.UserPrincipalName) -or
            [string]::IsNullOrWhiteSpace($user.LineURI)) {
            continue
        }
        if (-not $assignedByUpn.ContainsKey($user.UserPrincipalName)) {
            $assignedByUpn[$user.UserPrincipalName] = $user
        }
    }
    $assignedUsers = @(
        $assignedByUpn.Values |
            Sort-Object UserPrincipalName |
            ForEach-Object {
                [PSCustomObject]@{
                    UserPrincipalName  = $_.UserPrincipalName
                    PhoneNumber        = ConvertTo-PhoneNumber -Value $_.LineURI
                    VoiceRoutingPolicy = $_.OnlineVoiceRoutingPolicy
                    TeamsCallingPolicy = $_.TeamsCallingPolicy
                }
            }
    )
    Export-PrepCsv -Row $assignedUsers -Path $assignedPath -Header $assignedHeaders
}

Write-Host ''
Write-Host 'Teams Phone prep export complete (read-only).' -ForegroundColor Green
Write-Host ("  {0}  ({1} rows)" -f $rolloutPath, $rolloutPrep.Count) -ForegroundColor Green
Write-Host ("  {0}  ({1} rows)" -f $unassignedPath, $unassignedNumbers.Count) -ForegroundColor Green
Write-Host ("  {0}  ({1} rows)" -f $locationPath, $locations.Count) -ForegroundColor Green
if ($IncludeAssignedUsers) {
    Write-Host ("  {0}  ({1} rows)" -f $assignedPath, $assignedUsers.Count) -ForegroundColor Green
}
Write-Host ''
Write-Host 'Fill PhoneNumber (and LocationId for Calling Plan) in teams-rollout-prep.csv,' -ForegroundColor Yellow
Write-Host 'then paste or upload it at https://error404loop.com/teams-phone-builder/' -ForegroundColor Yellow
Write-Host 'Use teams-locations.csv and teams-unassigned-numbers.csv as lookup lists while you fill the prep file.' -ForegroundColor Yellow
if ($IncludeAssignedUsers) {
    Write-Host 'teams-assigned-users.csv is for audit or Teams Phone Builder Bulk Offboard.' -ForegroundColor Yellow
}
