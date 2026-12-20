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
