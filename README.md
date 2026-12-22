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
