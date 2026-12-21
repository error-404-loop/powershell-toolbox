<#
.SYNOPSIS
  Checks machines for a pending reboot.
.DESCRIPTION
  Uses PowerShell remoting (Invoke-Command) to test the three standard
  pending-reboot signals on each target:
    - Component Based Servicing: HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending
    - Windows Update: HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired
    - PendingFileRenameOperations in the Session Manager key
  Handy after patch night to find the machines that quietly never
  restarted. Read-only - reboots nothing. Requires WinRM remoting to
  be enabled on the targets.
.PARAMETER ComputerName
  One or more computer names to check.
.PARAMETER CsvPath
  Path for the CSV export. Defaults to .\PendingRebootReport.csv.
  Pass an empty string to skip the export.
.EXAMPLE
  .\Get-PendingReboot.ps1 -ComputerName ws-1042, srv-01
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string[]]$ComputerName,
    [string]$CsvPath = ".\PendingRebootReport.csv"
)

$checkBlock = {
    $cbs = Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending'
    $wu  = Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired'
    $pfr = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' `
        -Name PendingFileRenameOperations -ErrorAction SilentlyContinue).PendingFileRenameOperations
    [PSCustomObject]@{
        Computer         = $env:COMPUTERNAME
        CbsRebootPending = $cbs
        WuRebootRequired = $wu
        PendingFileRename = [bool]$pfr
        PendingReboot    = $cbs -or $wu -or [bool]$pfr
    }
}

$report = Invoke-Command -ComputerName $ComputerName -ScriptBlock $checkBlock `
    -ErrorAction SilentlyContinue -ErrorVariable unreachable |
    Select-Object Computer, CbsRebootPending, WuRebootRequired, PendingFileRename, PendingReboot

foreach ($err in $unreachable) {
    Write-Warning "Unreachable: $($err.TargetObject)"
}

if ($CsvPath -and $report) {
    $report | Export-Csv -Path $CsvPath -NoTypeInformation
    Write-Host "Exported report to $CsvPath" -ForegroundColor Green
}

$report
