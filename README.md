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
| Get-SystemInfo.ps1 | One-screen health snapshot of the local machine |
| Get-PasswordExpiryReport.ps1 | Password expiry report (users whose passwords expire soon) |
| Export-ADPhoneBook.ps1 | Exports a staff phone book from Active Directory to CSV and/or HTML |
| Export-TeamsPhonePrep.ps1 | Read-only Teams Phone export: rollout-prep, unassigned numbers, and E911 locations as CSVs for [Teams Phone Builder](https://error404loop.com/teams-phone-builder/) |
| Find-LockedOutUsers.ps1 | Lists locked-out AD accounts and unlocks them after confirmation |
| Get-DescriptionAudit.ps1 | Audits the AD Description field for redundant "Last, First" values |
| Get-InactiveADUsers.ps1 | Finds enabled AD accounts that have not logged on recently |
| Get-LicenseReport.ps1 | Microsoft 365 license report: per-SKU assigned vs available, plus which user holds what |
| Get-LowDiskReport.ps1 | Reports low disk space across machines via CIM |
| Get-MFAStatusReport.ps1 | Lists users who have no MFA method registered in Entra ID |
| Get-PendingReboot.ps1 | Checks machines for a pending reboot |
| Get-ServiceAccountAudit.ps1 | Audits AD for likely service accounts and the risky flags on them |
| Get-StaleGuests.ps1 | Finds stale Entra ID guest accounts |
| Get-TeamsOwnerCheck.ps1 | Finds Microsoft 365 groups and Teams with fewer than two owners |

## Ground rules

- No personal, customer, or company data in this repo — ever.
- No real server names, usernames, passwords, tenant IDs, or API keys. Use placeholders like `<server>`, `<user>`, `<tenant>`.
- Scripts here are my personal notes and helpers, not official guidance. Test before using them in production.
- If a command is untested, mark it as such.

## How to use

1. Read the guide first — [sysadmin-basics.md](sysadmin-basics.md), [microsoft-365.md](microsoft-365.md), [teams-admin.md](teams-admin.md), [teams-calling-resources.md](teams-calling-resources.md).
2. Run scripts from `scripts/` with PowerShell 7+ where possible.
3. Change the placeholders before running anything: `<server>`, `<user>`, `<tenant>`, `<group>`.
4. Never paste output containing real usernames, email addresses, or tenant details into issues or PRs.

## Reference docs

- [Microsoft Learn — PowerShell](https://learn.microsoft.com/powershell/)
- [Microsoft Learn — Active Directory](https://learn.microsoft.com/windows-server/identity/ad-ds/)
- [Microsoft 365 admin center](https://admin.microsoft.com/)
- [Microsoft Teams admin center](https://admin.teams.microsoft.com/)
