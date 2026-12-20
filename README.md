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
| [scripts/](scripts/) | Ready-to-run scripts built from these commands |

## Ground rules

- `Get-Help <cmdlet> -Examples` is your friend — every cmdlet ships with examples.
- Run `Get-Command -Module <ModuleName>` to see everything a module can do.
- Test destructive commands with `-WhatIf` first where supported.
