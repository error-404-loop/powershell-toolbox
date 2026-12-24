<#
.SYNOPSIS
    Rewrites Active Directory user Description values from "Lastname, Firstname" to "Firstname Lastname".

.DESCRIPTION
    Finds AD users whose Description matches the "Lastname, Firstname" pattern and rewrites it
    as "Firstname Lastname" (for example, "Becker, Ryan" becomes "Ryan Becker").

    Safety rails:
      - Only descriptions with exactly one comma are touched. Anything else is skipped and
        logged for manual review (no comma, empty parts, or extra commas like "Doe, Jane, Jr.").
      - Runs in preview mode by default: nothing changes until you add -Apply.
      - Even with -Apply, -WhatIf and -Confirm work as usual (SupportsShouldProcess).
      - A CSV report of every user considered (old value, new value, action taken or skip
        reason) is always written, so the change can be reviewed or rolled back.

    Pair with Get-DescriptionAudit.ps1: audit first, run this in preview, review the CSV,
    then run with -Apply.

.PARAMETER SearchBase
    Optional distinguished name of the OU to limit the search to. Defaults to the whole domain.

.PARAMETER Server
    Optional domain controller to run against. Defaults to the default DC for the logon domain.

.PARAMETER ReportPath
    Where to write the CSV report. Defaults to .\Description-NameFlip-<timestamp>.csv.

.PARAMETER IncludeDisabled
    Include disabled user accounts. By default only enabled accounts are processed.

.EXAMPLE
    .\Set-DescriptionNameOrder.ps1
    Preview only: shows what would change and writes the report. No AD changes are made.

.EXAMPLE
    .\Set-DescriptionNameOrder.ps1 -SearchBase "OU=Staff,DC=example,DC=local" -Apply
    Applies the rewrite to matching users in the Staff OU and writes the report.

.NOTES
    Requires the ActiveDirectory module (RSAT) and permission to write the description
    attribute on the target user objects.
    Author: Ryan Becker (error404loop) — powershell-toolbox
#>
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param(
    [Parameter()]
    [string]$SearchBase,

    [Parameter()]
    [string]$Server,

    [Parameter()]
    [string]$ReportPath = ".\Description-NameFlip-$(Get-Date -Format 'yyyyMMdd-HHmmss').csv",

    [Parameter()]
    [switch]$IncludeDisabled,

    [Parameter()]
    [switch]$Apply
)

Import-Module ActiveDirectory -ErrorAction Stop

$getParams = @{
    Filter     = '*'
    Properties = 'Description', 'Enabled'
}
if ($SearchBase) { $getParams.SearchBase = $SearchBase }
if ($Server)     { $getParams.Server = $Server }

$users = Get-ADUser @getParams | Where-Object {
    -not [string]::IsNullOrWhiteSpace($_.Description) -and
    ($IncludeDisabled -or $_.Enabled)
}

$results = foreach ($user in $users) {
    $old = $user.Description.Trim()
    $row = [ordered]@{
        SamAccountName = $user.SamAccountName
        Name           = $user.Name
        OldDescription = $old
        NewDescription = ''
        Action         = ''
        Reason         = ''
    }

    $commaCount = ($old.ToCharArray() | Where-Object { $_ -eq ',' }).Count

    if ($commaCount -eq 0) {
        $row.Action = 'Skipped'
        $row.Reason = 'No comma - not in "Lastname, Firstname" format'
    }
    elseif ($commaCount -gt 1) {
        $row.Action = 'Skipped'
        $row.Reason = 'More than one comma - review manually (possible suffix or extra data)'
    }
    elseif ($old -match '^\s*(?<last>[^,]+?)\s*,\s*(?<first>.+?)\s*$') {
        $new = "$($Matches.first) $($Matches.last)"
        $row.NewDescription = $new

        if (-not $Apply) {
            $row.Action = 'Preview'
            $row.Reason = 'Preview mode - rerun with -Apply to make this change'
        }
        elseif ($PSCmdlet.ShouldProcess($user.DistinguishedName, "Set Description from '$old' to '$new'")) {
            try {
                $setParams = @{ Identity = $user.DistinguishedName; Description = $new }
                if ($Server) { $setParams.Server = $Server }
                Set-ADUser @setParams -ErrorAction Stop
                $row.Action = 'Changed'
            }
            catch {
                $row.Action = 'Failed'
                $row.Reason = $_.Exception.Message
            }
        }
        else {
            $row.Action = 'Skipped'
            $row.Reason = 'Declined by -Confirm or -WhatIf'
        }
    }
    else {
        $row.Action = 'Skipped'
        $row.Reason = 'Did not match the expected pattern'
    }

    [pscustomobject]$row
}

$results | Export-Csv -Path $ReportPath -NoTypeInformation -Encoding UTF8

$changed = ($results | Where-Object Action -eq 'Changed').Count
$preview = ($results | Where-Object Action -eq 'Preview').Count
$skipped = ($results | Where-Object Action -eq 'Skipped').Count
$failed  = ($results | Where-Object Action -eq 'Failed').Count

Write-Host ""
Write-Host "Mode:      $(if ($Apply) { 'APPLY' } else { 'PREVIEW (no changes made)' })"
Write-Host "Changed:   $changed"
Write-Host "Previewed: $preview"
Write-Host "Skipped:   $skipped"
Write-Host "Failed:    $failed"
Write-Host "Report:    $ReportPath"
