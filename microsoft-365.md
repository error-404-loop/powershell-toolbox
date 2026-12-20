# Microsoft 365 — Graph and Exchange Online

## Connect

```powershell
# Microsoft Graph (users, groups, licenses, devices)
Install-Module Microsoft.Graph -Scope CurrentUser   # first time only
Connect-MgGraph -Scopes "User.Read.All","Group.Read.All"
Get-MgContext                                       # confirm who/where you're connected

# Exchange Online (mailboxes, distribution groups, mail flow)
Install-Module ExchangeOnlineManagement -Scope CurrentUser
Connect-ExchangeOnline
```

## Users and licenses (Graph)
```powershell
Get-MgUser -All
Get-MgUser -UserId rbecker@contoso.com
Get-MgUser -Filter "startsWith(displayName,'Ryan')"
Get-MgUserLicenseDetail -UserId rbecker@contoso.com   # what licenses they actually have
Get-MgGroup -All
Get-MgGroupMember -GroupId <group-id>
```

## Mailboxes (Exchange Online)
```powershell
Get-Mailbox
Get-MailboxStatistics rbecker@contoso.com | Select-Object TotalItemSize, ItemCount
Get-MailboxPermission rbecker@contoso.com             # who can open it
Add-MailboxPermission -Identity shared@contoso.com -User rbecker -AccessRights FullAccess
Set-Mailbox rbecker@contoso.com -Type Shared          # convert to a shared mailbox
Get-DistributionGroup
Get-DistributionGroupMember "All Staff"
```

## Sign out when done
```powershell
Disconnect-ExchangeOnline
Disconnect-MgGraph
```
