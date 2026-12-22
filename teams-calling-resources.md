# Teams Calling (Teams Phone) — vetted resources

Curated December 21, 2026. Every item verified against its live repo/site on
that date. Full research notes: see the "Teams Calling PowerShell — Vetted
Shortlist" in Ryan's sysadmin goal files.

Safety key: **read-only** = queries/exports only. **Makes changes** = creates
or modifies tenant objects — pilot on test users/queues first. In a GCC
tenant, confirm each cmdlet/feature exists in the government cloud before
relying on it; most community material targets the commercial cloud.

## Tools & scripts

### Microsoft365DSC — config as code for AA / CQ / routing ⭐
- https://github.com/microsoft/Microsoft365DSC (MIT, Microsoft-led open source)
- Export live auto attendants, call queues, and voice routing policies to a
  PowerShell DSC file, keep it in Git, re-apply or clone it. Also drift
  monitoring. Export mode is read-only; applying makes changes.
- The actively maintained answer for backup/clone — start with export-only
  snapshots before changing anything. Test Teams resources in GCC first.

### Microsoft FastTrack — Teams Phone System snippets ⭐
- https://microsoft.github.io/FastTrack/r/teams-phone-system-snippets/
- Official Microsoft snippet: CSV in (UserPrincipalName, PhoneNumber,
  PhoneNumberType, LocationId, VoiceRoutingPolicy), assigns numbers with
  Set-CsPhoneNumberAssignment for Calling Plan / Operator Connect / Direct
  Routing, grants the voice routing policy. Published 2022, updated
  2024-10-21. Makes changes — pilot with 2–3 users first. Does not grant dial
  plans or calling policies; add your own Grant- loop for those.

### Direct Routing plumbing — no maintained builder exists
- Honest finding: no widely used, actively maintained community "Direct
  Routing builder" tool. Carrier samples exist (e.g.
  https://github.com/SMEA-IT/DirectRouting — a German carrier-trunk worked
  example; copy the pattern, replace FQDNs/patterns).
- The canonical skeleton is Microsoft Learn's "Configure call routing for
  Direct Routing": PSTN usage → voice route → voice routing policy → grant.
  A parameterized in-house script built on that is the normal end state.
- Microsoft365DSC covers the policy layer as code; SBC gateway objects
  (New-CsOnlinePSTNGateway) are native cmdlets.

### Emergency calling / E911 — native cmdlets + CSV discipline
- No standout maintained community bulk-LIS tool exists. Real-world standard:
  New-/Set-CsOnlineLisCivicAddress, CsOnlineLisLocation, CsOnlineLisSubnet,
  CsOnlineLisSwitch, CsOnlineLisPort, CsOnlineLisWirelessAccessPoint, plus
  New-CsTenantNetworkSite / New-CsTenantNetworkSubnet for dynamic emergency
  calling — driven by a checked-in CSV, or the Teams admin center CSV upload
  (which validates addresses as it goes).
- Module gotcha: Get-CsOnlineLisSubnet -Filter needs Teams PowerShell module
  8.0.0+. Keep the module current before a LIS session.
- GCC: verify dynamic emergency calling and PIDF-LO support
  (Set-CsOnlinePSTNGateway -PidfLoSupported) against your SBC and the GCC
  feature matrix. Kari's Law / RAY BAUM'S Act duties apply regardless.

## ⚠️ Avoid / eyes open

- **TeamsFunctions** (once the biggest Teams voice module) — effectively
  abandoned: last Gallery release 22.20.0 (2023), package unlisted, GitHub
  repo 404. Old blog posts still recommend it everywhere. Do not build on it.
- **Backup-TeamsConfig** (Lee Ford) — read-only backup/compare of policies,
  voice routing, queues, attendants. Dormant since Nov 2021; written for
  Teams module 2.x. Low risk to try, expect gaps; Microsoft365DSC export is
  the maintained replacement.
- **TeamsAACQTools** (ashhw) — Excel-driven bulk build of queues/attendants/
  resource accounts. Last commit Aug 2023; no license file (internal use
  only). Test in a dev tenant if a legacy Excel-driven build lands on your
  desk.

## Blogs & people (Teams calling specifically)

- **Luca Vitali** — https://lucavitali.wordpress.com — MVP; Ribbon SBC +
  Teams Voice automation (Azure Automation call-queue recipes). Closest
  match to hands-on SBC/voice work. Stick to 2023+ posts.
- **Empowering.Cloud (Tom Arbuthnot)** — https://empowering.cloud — monthly
  Teams/M365 change briefings; the early-warning feed for Teams Phone and
  licensing changes. Note: tomtalks.blog itself has gone quiet (last post
  Jan 2026) — follow Empowering.Cloud.
- **UCStatus (Randy Chapman)** — https://ucstatus.com — MVP; blog + podcast
  doing roadmap and Message Center triage so mid-project changes don't
  surprise you.
- **Martin Heusser** — https://heusser.pro — deep dives into how Teams Phone
  features actually behave (number spoofing, call-queue shared call history
  via PowerShell/Graph).
- **Josh Blalock** — MVP, now at Shure; content has shifted to Teams Rooms
  and devices. Follow for the room/device side, not voice routing.
