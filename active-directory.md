# Active Directory

Needs the ActiveDirectory module (RSAT). Install once:

```powershell
Get-WindowsCapability -Online -Name Rsat.ActiveDirectory*   # check
Add-WindowsCapability -Online -Name Rsat.ActiveDirectory.DS-LDS.Tools~~~~0.0.1.0
Import-Module ActiveDirectory
```

## Users
```powershell
Get-ADUser -Identity rbecker
Get-ADUser -Filter * -Properties Title, Department | Select-Object Name, Title, Department
Get-ADUser -Filter {Department -eq "IT"}
Search-ADAccount -LockedOut                       # everyone's least favorite morning
Unlock-ADAccount -Identity rbecker
Search-ADAccount -AccountDisabled
Search-ADAccount -PasswordExpired
Set-ADAccountPassword -Identity rbecker -Reset      # prompts for the new password
Set-ADUser -Identity rbecker -ChangePasswordAtLogon $true
Enable-ADAccount -Identity rbecker
Disable-ADAccount -Identity rbecker
```

## Groups
```powershell
Get-ADGroupMember -Identity "Domain Admins"
Add-ADGroupMember -Identity "IT Staff" -Members rbecker
Remove-ADGroupMember -Identity "IT Staff" -Members rbecker
Get-ADPrincipalGroupMembership rbecker              # every group a user belongs to
```

## Computers
```powershell
Get-ADComputer -Filter *
Get-ADComputer -Filter {OperatingSystem -like "*Server*"} -Properties OperatingSystem
Get-ADComputer -Identity ws-1042 -Properties LastLogonDate
```

## Quick reports
```powershell
# Users who have never logged on
Get-ADUser -Filter * -Properties LastLogonDate | Where-Object { -not $_.LastLogonDate }

# Export all enabled users to CSV
Get-ADUser -Filter {Enabled -eq $true} -Properties Title, Department |
  Select-Object Name, SamAccountName, Title, Department |
  Export-Csv .\enabled-users.csv -NoTypeInformation
```
