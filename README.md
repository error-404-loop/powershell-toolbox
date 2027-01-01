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
| Export-PhoneAssignments.ps1 | Exports all Teams phone number assignments (assigned and unassigned) with user details and emergency location info to CSV. Read-only. By Elio Carmelitano (MIT). |
| Export-TeamsPhonePrep.ps1 | Prepares users, resource accounts and a CSV for a new Teams Phone number assignment |
| Find-LockedOutUsers.ps1 | Lists accounts locked out in Active Directory |
| Get-DescriptionAudit.ps1 | Audits the AD Description attribute for accounts that haven't been cleaned up |
| Get-InactiveADUsers.ps1 | Audits inactive AD accounts for security review |
| Get-InactiveGuestAudit.ps1 | Audits Entra ID guest accounts for inactivity (90-day default) and writes a CSV report. Report-only by default; deletion stays off unless deliberately enabled. From PnP Script Samples. |
| Get-LicenseReport.ps1 | Licensing report: who is using (or not using) which license |
| Get-LowDiskReport.ps1 | Flags servers and computers that are running out of disk space |
| Get-MFAStatusReport.ps1 | Lists users missing MFA |
| Get-PendingReboot.ps1 | Flags machines with a pending reboot |
| Get-ServiceAccountAudit.ps1 | Lists service accounts and their password settings |
| Get-StaleGuests.ps1 | Flags Entra ID guest accounts that haven't been used in a while |
| Get-TeamsOwnerCheck.ps1 | Flags Teams whose owners have left the company |
| Recreate-DistributionGroup.ps1 | Recreates a synced on-prem distribution group as a cloud-only group in Exchange Online: -CreatePlaceHolder copies attributes and members to a hidden Cloud- placeholder and exports the addresses; -Finalize renames the placeholder and applies the original name and addresses. |
| Set-DescriptionNameOrder.ps1 | Rewrites AD user Description values from "Lastname, Firstname" to "Firstname Lastname". Preview by default — changes are made only with -Apply — and always writes a CSV report of changes and skips. |
| Start-ServiceDeskToolbox.ps1 | Menu-driven service desk toolbox: ping and port tests, AD user/computer lookup, lockout source, unlock, and password reset. Unlock and reset ask for confirmation (`-WhatIf` / `-Confirm`) and write an audit log. |

## Usage

- `.\scripts\Get-SystemInfo.ps1` — quick local health check
- `.\scripts\Get-MFAStatusReport.ps1` — audit MFA enrolment across users
- `.\scripts\Start-ServiceDeskToolbox.ps1` — service desk menu. Options 3–7 need the ActiveDirectory RSAT module. Options 4 (unlock) and 5 (password reset) ask for confirmation, support `-WhatIf` when the functions are called directly, and append an audit line (who, what, which account, result — never the password) to `%LOCALAPPDATA%\ServiceDeskToolbox\audit.log`. Override that path with `-AuditLogPath` or the `SERVICEDESKTOOLBOX_AUDITLOG` environment variable.
- Open any script in the `scripts/` folder and read its header comments before running it — they list requirements (module installs, permissions, expected outputs).
- Pester tests for the toolbox live in `tests/Start-ServiceDeskToolbox.Tests.ps1`.

## Notes

- Most scripts are report-only. A few *do* write output (CSV, HTML, email) — read the header before running them.
- `Start-ServiceDeskToolbox.ps1` can change AD (unlock and password reset). Those actions use PowerShell's built-in confirmation prompt, and `-WhatIf` shows the change without making it.
- Scripts that talk to Entra ID / Microsoft Graph need an app registration or delegated permissions — see the `microsoft-365.md` notes before running them.
- This toolbox was started after watching [this video](https://www.youtube.com/watch?v=3h1zJ3wV3Zg) and is still work in progress.
