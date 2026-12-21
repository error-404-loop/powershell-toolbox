# PowerShell Toolbox

A growing reference of everyday PowerShell for sysadmin work — the commands
that used to live in sticky notes and `script_final_v2_REAL.ps1`.

## Contents

| File | What's in it |
| --- | --- |
| [sysadmin-basics.md](sysadmin-basics.md) | Local machine, services, processes, event logs, networking |
| [active-directory.md](active-directory.md) | AD users, computers, groups, locked accounts, password resets |
| [microsoft-365.md](microsoft-365.md) | Connecting to Graph and Exchange Online, users and mailboxes |
| [teams-admin.md](teams-admin.md) | Teams users, policies, call queues and auto attendants |
| [scripts/](scripts/) | Ready-to-run scripts built from these commands (listed below) |

## Scripts

| Script | What it does |
| --- | --- |
| Get-SystemInfo.ps1 | One-screen health snapshot of the local machine |
| Find-LockedOutUsers.ps1 | Lists locked-out AD accounts, unlocks after confirmation |
| Export-ADPhoneBook.ps1 | Exports a staff phone book from AD to CSV and/or a searchable HTML page |
| Get-InactiveADUsers.ps1 | Enabled accounts with no logon in 90+ days (or ever) |
| Get-PasswordExpiryReport.ps1 | Users whose passwords expire within the next 14 days |
| Get-ServiceAccountAudit.ps1 | Likely service accounts and their risky flags (never-expires passwords, SPNs) |
| Get-DescriptionAudit.ps1 | Classifies AD Description values: redundant "Last, First", empty, or exception — with a full backup export |
| Get-LicenseReport.ps1 | M365 licenses per SKU (assigned vs available) and per user, via Graph |
| Get-MFAStatusReport.ps1 | Users with no MFA method registered, via Graph |
| Get-StaleGuests.ps1 | Entra ID guests who are stale or never signed in, via Graph |
| Get-TeamsOwnerCheck.ps1 | Teams / M365 groups with fewer than two owners, via Graph |
| Get-LowDiskReport.ps1 | Low disk space across machines or an AD OU, via CIM |
| Get-PendingReboot.ps1 | Pending-reboot check across machines, via remoting |

Every script is read-only by default and exports CSV where it produces a report.

## Ground rules

- `Get-Help <cmdlet> -Examples` is your friend — every cmdlet ships with examples.
- Run `Get-Command -Module <ModuleName>` to see everything a module can do.
- Test destructive commands with `-WhatIf` first where supported.
