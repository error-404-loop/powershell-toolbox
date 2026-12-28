# PowerShell Toolbox

A place to keep the PowerShell commands and scripts I actually use, so I don't have to re-Google them every time.

## Contents

| File | What's in it |
| --- | --- |
| [sysadmin-basics.md](sysadmin-basics.md) | Daily sysadmin PowerShell: AD, files, services, disk, printers, networking, Windows Update, event logs |
| [microsoft-365.md](microsoft-365.md) | Microsoft 365 / Entra ID / Exchange Online / Teams / SharePoint Online |
| [teams-admin.md](teams-admin.md) | Microsoft Teams administration (users, policies, meetings, calling, phone numbers) |
| [teams-calling-resources.md](teams-calling-resources.md) | Teams Calling: vetted tools, scripts and blogs (Microsoft365DSC, FastTrack, who to follow, what to avoid) |
| [scripts/](scripts/) | Ready-to-run scripts built from these commands (listed below) |

## Scripts

| Script | What it does |
| --- | --- |
| Get-SystemInfo.ps1 | Collects OS, hardware, uptime, and disk/network status. |
| Get-PasswordExpiryReport.ps1 | Lists users whose passwords expire soon. |
| Export-ADPhoneBook.ps1 | Exports an Active Directory phone book (CSV). |
| Export-PhoneAssignments.ps1 | Exports phone number assignments for Teams users. |
| Export-TeamsPhonePrep.ps1 | Prepares a Teams phone assignment CSV for import. |
| Find-LockedOutUsers.ps1 | Finds locked-out Active Directory accounts. |
| Get-DescriptionAudit.ps1 | Audits computer descriptions in Active Directory. |
| Get-InactiveADUsers.ps1 | Lists inactive Active Directory users. |
| Get-InactiveGuestAudit.ps1 | Audits inactive Entra ID guest accounts. |
| Get-LicenseReport.ps1 | Reports Microsoft 365 license usage. |
| Get-LowDiskReport.ps1 | Lists computers with low disk space. |
| Get-MFAStatusReport.ps1 | Reports MFA status for Entra ID users. |
| Get-PendingReboot.ps1 | Lists computers with a pending reboot. |
| Get-ServiceAccountAudit.ps1 | Audits service accounts in Active Directory. |
| Get-StaleGuests.ps1 | Lists stale Entra ID guest accounts. |
| Get-TeamsOwnerCheck.ps1 | Checks Teams owners in Microsoft Teams. |
| Recreate-DistributionGroup.ps1 | Recreates a synced on-prem distribution group as a cloud-only group in Exchange Online: -CreatePlaceHolder copies attributes and members to a hidden Cloud- placeholder and exports the addresses; -Finalize renames the placeholder and applies the original name and addresses. |
| Set-DescriptionNameOrder.ps1 | Reorders computer descriptions by name. |

## Usage

To run a script, open PowerShell and run:

```powershell
Set-Location scripts
.\Get-SystemInfo.ps1
```

- Some scripts need admin rights — right-click PowerShell and choose Run as administrator.
- Microsoft 365 scripts need the right modules, e.g. `Microsoft.Graph` and `ExchangeOnlineManagement`.

## Learning

I use this repo alongside the notes on my YouTube channel: https://www.youtube.com/@SysAdminScribbles
