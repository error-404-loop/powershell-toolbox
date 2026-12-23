# Microsoft Teams admin

## Connect
```powershell
Install-Module MicrosoftTeams -Scope CurrentUser    # first time only
Connect-MicrosoftTeams
Get-CsTenant | Select-Object DisplayName            # confirm you're in the right tenant
```

## Users
```powershell
Get-CsOnlineUser
Get-CsOnlineUser -Identity rbecker@contoso.com
Get-CsOnlineUser -Filter {FeatureTypes -contains "Phone System"}   # who has Teams Phone
Get-CsOnlineVoiceUser
Get-CsOnlineUser -Identity rbecker@contoso.com | Select-Object DisplayName, LineURI, EnterpriseVoiceEnabled, OnlineVoiceRoutingPolicy, TenantDialPlan, TeamsCallingPolicy   # one-line voice snapshot
```

## Teams and channels
```powershell
Get-Team
Get-Team -DisplayName "IT Staff"
Get-Team -Archived $true                            # find archived Teams
Get-TeamUser -GroupId <group-id>
Add-TeamUser -GroupId <group-id> -User rbecker@contoso.com -Role Owner   # add a backup owner
Get-TeamChannel -GroupId <group-id>
```

## Policies (view and assign)
```powershell
Get-CsTeamsClientConfiguration          # tenant-wide client settings
Get-CsTeamsMeetingPolicy
Get-CsTeamsMessagingPolicy
Get-CsTeamsCallingPolicy
Grant-CsTeamsMeetingPolicy -Identity rbecker@contoso.com -PolicyName "AllOn"
Grant-CsTeamsMessagingPolicy -Identity rbecker@contoso.com -PolicyName $null   # back to global
Grant-CsTeamsCallingPolicy -Identity rbecker@contoso.com -PolicyName "<policy-name>"
```

## Bulk / batch policy assignment
Assign a calling, meeting, or other supported policy to a list of users.
The job runs asynchronously (up to 5,000 users per batch). Use a SIP
address or object ID — a UPN that differs from the SIP address will fail.
```powershell
$users = @("rbecker@contoso.com", "<user>@contoso.com")
New-CsBatchPolicyAssignmentOperation -PolicyType TeamsCallingPolicy -PolicyName "<policy-name>" -Identity $users   # or TeamsMeetingPolicy
Get-CsBatchPolicyAssignmentOperation                # status of batch jobs from the last 30 days
Get-CsBatchPolicyAssignmentOperation -Identity <operation-id>   # per-user results for one job
```

## Teams Phone — call queues and auto attendants
```powershell
Get-CsCallQueue
Get-CsCallQueue -Identity <queue-id>
Get-CsAutoAttendant
Get-CsAutoAttendant -Identity <aa-id>
Get-CsOnlineApplicationInstance                     # resource accounts for call queues and auto attendants
```

Call queues connect callers to agents through a **conference** by default —
that is the recommended mode. The legacy transfer mode is being retired,
so if a queue behaves oddly, check it is still on conference mode.

## Phone numbers
```powershell
Get-CsPhoneNumberAssignment
Get-CsPhoneNumberAssignment -PstnAssignmentStatus Unassigned   # available numbers ready to assign
Set-CsPhoneNumberAssignment -Identity rbecker@contoso.com -PhoneNumber +15755550100 -PhoneNumberType CallingPlan
Remove-CsPhoneNumberAssignment -Identity rbecker@contoso.com -RemoveAll   # offboarding — unassign every number
Get-CsOnlineDialPlan
```

## Emergency (E911) locations
```powershell
Get-CsOnlineLisLocation                             # emergency location GUIDs for -LocationId
```

## Bulk provisioning from CSV (Teams Phone rollout)
Adapted from Microsoft FastTrack's official Teams Phone snippet
(microsoft.github.io/FastTrack/r/teams-phone-system-snippets/).
CSV columns: UserPrincipalName, PhoneNumber, PhoneNumberType, LocationId,
VoiceRoutingPolicy. PhoneNumberType is CallingPlan, OperatorConnect, or
DirectRouting. LocationId is required for Calling Plan numbers (emergency
location). Pilot with 2–3 users before running the full list.
```powershell
$users = Import-Csv .\teams-phone-users.csv
foreach ($user in $users) {
    if ($user.PhoneNumberType -eq "CallingPlan") {
        Set-CsPhoneNumberAssignment -Identity $user.UserPrincipalName -PhoneNumber $user.PhoneNumber -PhoneNumberType CallingPlan -LocationId $user.LocationId
    } else {
        Set-CsPhoneNumberAssignment -Identity $user.UserPrincipalName -PhoneNumber $user.PhoneNumber -PhoneNumberType $user.PhoneNumberType
    }
    if ($user.VoiceRoutingPolicy) {
        Grant-CsOnlineVoiceRoutingPolicy -Identity $user.UserPrincipalName -PolicyName $user.VoiceRoutingPolicy
    }
    # Add Grant-CsTenantDialPlan / Grant-CsTeamsCallingPolicy here if your
    # design assigns those per user.
}
```

## Export CSVs for Teams Phone Builder (read-only)
`scripts/Export-TeamsPhonePrep.ps1` pulls Enterprise Voice users who
still have no LineURI, unassigned numbers, and E911 locations into
CSVs. `teams-rollout-prep.csv` already has the Bulk Assign headers
Teams Phone Builder expects (UserPrincipalName, PhoneNumber,
PhoneNumberType, LocationId, VoiceRoutingPolicy, TeamsCallingPolicy).
Fill PhoneNumber — and LocationId for Calling Plan — then paste or
upload the file at https://error404loop.com/teams-phone-builder/.
The builder runs locally in the browser and generates the assignment
PowerShell; this export itself changes nothing in the tenant.
```powershell
.\Export-TeamsPhonePrep.ps1
.\Export-TeamsPhonePrep.ps1 -DefaultPhoneNumberType DirectRouting
.\Export-TeamsPhonePrep.ps1 -IncludeAssignedUsers          # also writes teams-assigned-users.csv for audit / Bulk Offboard
.\Export-TeamsPhonePrep.ps1 -TeamsEnvironmentName TeamsGCCH   # GCC High; omit for commercial or GCC
.\Export-TeamsPhonePrep.ps1 -SkipConnect                   # already connected to MicrosoftTeams
```

Curated tools and blogs for Teams Calling (Microsoft365DSC, FastTrack,
what to avoid, who to follow): see `teams-calling-resources.md`.
