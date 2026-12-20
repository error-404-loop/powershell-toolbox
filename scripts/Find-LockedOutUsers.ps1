<#
.SYNOPSIS
  Lists locked-out AD accounts and unlocks them after confirmation.
  Requires the ActiveDirectory module (RSAT).
.EXAMPLE
  .\Find-LockedOutUsers.ps1
#>
Import-Module ActiveDirectory

$locked = Search-ADAccount -LockedOut
if (-not $locked) {
    Write-Host "No locked-out accounts. Quiet morning." -ForegroundColor Green
    return
}

$locked | Select-Object Name, SamAccountName, LockedOut

foreach ($user in $locked) {
    $answer = Read-Host "Unlock $($user.SamAccountName)? (y/n)"
    if ($answer -eq 'y') {
        Unlock-ADAccount -Identity $user.SamAccountName
        Write-Host "Unlocked $($user.SamAccountName)" -ForegroundColor Green
    }
}
