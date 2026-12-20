# Sysadmin basics (local machine)

## System info
```powershell
Get-ComputerInfo                      # OS, hardware, BIOS — the full picture
Get-ComputerInfo -Property OsName, OsVersion, CsName
Get-HotFix                            # installed Windows updates
Get-CimInstance Win32_OperatingSystem | Select-Object LastBootUpTime
```

## Services and processes
```powershell
Get-Service                           # all services and their status
Get-Service -Name spooler             # one service
Restart-Service -Name spooler
Get-Process | Sort-Object CPU -Descending | Select-Object -First 10
Stop-Process -Name notepad            # careful — no undo
```

## Disk and storage
```powershell
Get-PSDrive -PSProvider FileSystem    # free space per drive
Get-Volume                            # volumes, health, size remaining
Get-ChildItem C:\ -Recurse | Measure-Object Length -Sum   # folder size hunting
```

## Event logs
```powershell
Get-WinEvent -LogName System -MaxEvents 50
Get-WinEvent -FilterHashtable @{LogName='System'; Level=1,2; StartTime=(Get-Date).AddDays(-1)}
```

## Networking
```powershell
Get-NetIPConfiguration                # the ipconfig replacement
Get-NetAdapter                        # NICs and link status
Test-Connection 8.8.8.8               # ping
Test-NetConnection dc01 -Port 389     # ping + TCP port test in one
Resolve-DnsName github.com            # nslookup replacement
Clear-DnsClientCache                  # ipconfig /flushdns
Get-NetTCPConnection -State Listen    # what's listening, and on which port
```

## Local users and groups
```powershell
Get-LocalUser
Get-LocalGroupMember -Group Administrators
Disable-LocalUser -Name guest
```

## Scheduled tasks
```powershell
Get-ScheduledTask
Get-ScheduledTaskInfo -TaskName "My Task"
Start-ScheduledTask -TaskName "My Task"
```
