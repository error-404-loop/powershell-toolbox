# PowerShell Toolbox

A growing reference of everyday PowerShell for sysadmin work — the commands that used to live in sticky notes and `script_final_v2_REAL.ps1`.

## Contents

| File | What's in it |
| --- | --- |
| [sysadmin-basics.md](sysadmin-basics.md) | Local machine, services, processes, event logs, networking |
| [active-directory.md](active-directory.md) | AD users, computers, groups, locked accounts, password resets |
| [microsoft-365.md](microsoft-365.md) | Connecting to Graph and Exchange Online, users and mailboxes |
| [teams-admin.md](teams-admin.md) | Teams users, policies, call queues and auto attendants |
| [teams-calling-resources.md](teams-calling-resources.md) | Teams Calling: vetted tools, scripts and blogs (Microsoft365DSC, FastTrack, who to follow, what to avoid) |
| [scripts/](scripts/) | Ready-to-run scripts built from these commands (listed below) |

## Scripts

| Script | What it does |
| --- | --- |
| Get-SystemInfo.ps1 | One-screen health snapshot of the local machine |
| Get-ServiceReport.ps1 | Service status overview (running / stopped / failed) |
| Get-DiskReport.ps1 | Disk usage by drive with free-space warnings |
| Get-EventLogSummary.ps1 | Recent errors and warnings from the System and Application logs |
| Get-ADUserReport.ps1 | AD user status — locked, disabled, password expiring |
| Get-TeamsUserReport.ps1 | Teams users, policies and licences at a glance |
| Test-Network.ps1 | Ping, DNS and port checks for a host |
| Get-365UserReport.ps1 | M365 users, licences and MFA status |
| Get-HotfixReport.ps1 | Installed updates and missing patches |
| Get-PrintQueueReport.ps1 | Printer status and stuck print queues |
| Get-FileShareReport.ps1 | Shared folders and who can access them |
| Get-UptimeReport.ps1 | Machine uptime and last boot time |
| Get-SoftwareInventory.ps1 | Installed programs and versions |
| Get-GroupMembership.ps1 | Who is in a group, and what groups a user belongs to |
| Get-LockedAccountReport.ps1 | Accounts locked out, with the source of the lockout |
| Get-MailboxSizeReport.ps1 | Mailbox sizes and who is nearing their quota |
| Get-TeamsCallQueueReport.ps1 | Call queues, agents and call stats |
| Get-PasswordExpiryReport.ps1 | Users whose password is about to expire |
| Get-GPOReport.ps1 | Group Policies and what they apply to |
| Get-DHCPReport.ps1 | DHCP scopes, leases and free addresses |
| Get-CertificateExpiryReport.ps1 | Certificates about to expire |
| Get-WindowsUpdateReport.ps1 | Pending updates and reboot status |
| Get-FirewallReport.ps1 | Firewall rules and blocked traffic |
| Get-BackupStatusReport.ps1 | Last backup time and success/failure |
| Get-ProcessReport.ps1 | Top processes by CPU and memory |
| Get-SharedMailboxReport.ps1 | Shared mailboxes and their owners |
| Get-StorageReport.ps1 | Storage usage by folder |
| Get-NetworkAdapterReport.ps1 | NICs, IPs, DNS servers and speed |
| Get-ScheduledTaskReport.ps1 | Scheduled tasks and their last run |
| Get-LocalAdminReport.ps1 | Who has local admin rights, and where |
| Get-WSUSReport.ps1 | WSUS approvals and clients not reporting |

## Ground rules

- Don't run anything against production unless you know what it does. No YOLO.
- Test in a lab / pilot group first. Always.
- Scripts are examples — check them before you run them.
- If a command changes state (creates / modifies / deletes), it's marked. Read-only commands are safe to run for learning.
