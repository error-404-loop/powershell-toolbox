<#
.SYNOPSIS
  Quick one-screen health snapshot of the local machine.
.EXAMPLE
  .\Get-SystemInfo.ps1
#>
$os = Get-CimInstance Win32_OperatingSystem
$cs = Get-CimInstance Win32_ComputerSystem

[PSCustomObject]@{
    ComputerName = $env:COMPUTERNAME
    OS           = $os.Caption
    Version      = $os.Version
    Uptime       = (Get-Date) - $os.LastBootUpTime
    RAM_GB       = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
    FreeRAM_GB   = [math]::Round($os.FreePhysicalMemory / 1MB, 1)
    LastHotFix   = (Get-HotFix | Sort-Object InstalledOn -Descending | Select-Object -First 1).HotFixID
} | Format-List

Get-PSDrive -PSProvider FileSystem |
    Select-Object Name,
        @{N='Used_GB'; E={[math]::Round($_.Used/1GB,1)}},
        @{N='Free_GB'; E={[math]::Round($_.Free/1GB,1)}}
