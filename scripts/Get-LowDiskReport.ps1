<#
.SYNOPSIS
  Reports low disk space across machines via CIM.
.DESCRIPTION
  Queries fixed local drives (DriveType 3) on each target machine with
  Get-CimInstance Win32_LogicalDisk and flags drives whose free space
  is under the -FreePercentThreshold. Targets come from -ComputerName,
  or from every enabled computer in an AD OU with -SearchBase.
  Machines that don't answer are listed as unreachable rather than
  silently skipped. Read-only.
.PARAMETER ComputerName
  One or more computer names to check.
.PARAMETER SearchBase
  AD OU distinguished name - checks every enabled computer in it.
  Requires the ActiveDirectory module (RSAT).
.PARAMETER FreePercentThreshold
  Flag drives with less than this percent free. Default 10.
.PARAMETER CsvPath
  Path for the CSV export. Defaults to .\LowDiskReport.csv.
  Pass an empty string to skip the export.
.EXAMPLE
  .\Get-LowDiskReport.ps1 -ComputerName ws-1042, ws-1043
.EXAMPLE
  .\Get-LowDiskReport.ps1 -SearchBase "OU=Workstations,DC=contoso,DC=com" -FreePercentThreshold 15
#>
[CmdletBinding(DefaultParameterSetName = 'List')]
param(
    [Parameter(ParameterSetName = 'List')]
    [string[]]$ComputerName,

    [Parameter(ParameterSetName = 'OU')]
    [string]$SearchBase,

    [int]$FreePercentThreshold = 10,
    [string]$CsvPath = ".\LowDiskReport.csv"
)

if ($SearchBase) {
    Import-Module ActiveDirectory
    $ComputerName = (Get-ADComputer -Filter { Enabled -eq $true } -SearchBase $SearchBase).Name
}
if (-not $ComputerName) {
    Write-Warning "Give me -ComputerName or -SearchBase so I know what to check."
    return
}

$report = foreach ($computer in $ComputerName) {
    try {
        Get-CimInstance -ClassName Win32_LogicalDisk -ComputerName $computer `
            -Filter "DriveType = 3" -ErrorAction Stop |
            ForEach-Object {
                $freePercent = [math]::Round(($_.FreeSpace / $_.Size) * 100, 1)
                [PSCustomObject]@{
                    Computer   = $computer
                    Drive      = $_.DeviceID
                    Size_GB    = [math]::Round($_.Size / 1GB, 1)
                    Free_GB    = [math]::Round($_.FreeSpace / 1GB, 1)
                    FreePct    = $freePercent
                    LowSpace   = $freePercent -lt $FreePercentThreshold
                    Reachable  = $true
                }
            }
    } catch {
        [PSCustomObject]@{
            Computer = $computer; Drive = $null; Size_GB = $null
            Free_GB = $null; FreePct = $null; LowSpace = $null; Reachable = $false
        }
        Write-Warning "$computer unreachable: $($_.Exception.Message)"
    }
}

if ($CsvPath) {
    $report | Export-Csv -Path $CsvPath -NoTypeInformation
    Write-Host "Exported report to $CsvPath" -ForegroundColor Green
}

$report | Where-Object LowSpace | Format-Table -AutoSize
$report
