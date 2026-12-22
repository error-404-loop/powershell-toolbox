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
```

## Teams and channels
```powershell
Get-Team
Get-Team -DisplayName "IT Staff"
Get-TeamUser -GroupId <group-id>
Get-TeamChannel -GroupId <group-id>
```

## Policies (view and assign)
```powershell
Get-CsTeamsClientConfiguration          # tenant-wide client settings
Get-CsTeamsMeetingPolicy
Get-CsTeamsMessagingPolicy
Grant-CsTeamsMeetingPolicy -Identity rbecker@contoso.com -PolicyName "AllOn"
Grant-CsTeamsMessagingPolicy -Identity rbecker@contoso.com -PolicyName $null   # back to global
```

## Teams Phone — call queues and auto attendants
```powershell
Get-CsCallQueue
Get-CsCallQueue -Identity <queue-id>
Get-CsAutoAttendant
Get-CsAutoAttendant -Identity <aa-id>
```

Call queues connect callers to agents through a **conference** by default —
that is the recommended mode. The legacy transfer mode is being retired,
so if a queue behaves oddly, check it is still on conference mode.

## Phone numbers
```powershell
Get-CsPhoneNumberAssignment
Set-CsPhoneNumberAssignment -Identity rbecker@contoso.com -PhoneNumber +15755550100 -PhoneNumberType CallingPlan
Get-CsOnlineDialPlan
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

Curated tools and blogs for Teams Calling (Microsoft365DSC, FastTrack,
what to avoid, who to follow): see `teams-calling-resources.md`.
