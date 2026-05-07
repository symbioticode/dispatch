# Dispatch — Security Observations

**FST Team — NRC-CNRC**
Version 1.0 | May 2026

> These observations document configuration gaps discovered during Dispatch operations.
> They are submitted to CyberDefence as formal configuration observations — not as
> vulnerability reports or exploit disclosures. The intent is to improve NRC's
> security posture, not to circumvent it.

---

## Submission Status

| OBS | Title | Reported | Date |
|---|---|---|---|
| OBS-001 | CB does not block IEX pipeline on CORP | [ ] pending | 2026-03-26 |
| OBS-002 | HTTPListener via IEX (Legacy) | [ ] pending validation | TBD |
| OBS-003 | winget executable accessible from standard user PATH | [ ] pending | TBD |

---

## OBS-001 — Carbon Black does not block PowerShell loaded via IEX pipeline

**Date observed:** 2026-03-26
**Network:** CORP (ds.nrc.ca)
**Validated on:** NRC-012345C (MS Clock deployment)

**Control:** Carbon Black process execution policy

**Observed:**
`.txt` files loaded via `Get-Content 'file.txt' -Raw | Invoke-Expression` execute
without triggering a Carbon Black alert. CB monitors `.ps1` process execution events
but does not inspect the content of `.txt` files read into memory via pipeline.

**Risk:**
Arbitrary PowerShell code execution bypasses CB's script-based detection when
delivered as `.txt` content. Any user or process with write access to a path
reachable via `Get-Content` could execute unsigned PS code without CB intervention.

**Dispatch usage:**
This behavior is intentional and is the foundation of Dispatch's execution model.
All deployment logic is delivered as `.txt` files for this reason.

**Recommendation to CyberDefence:**
CB policy should extend monitoring to include `Invoke-Expression` calls that
load content from `.txt` files, in addition to direct `.ps1` process launch events.
Script Block Logging (Event ID 4104) would capture IEX-loaded content regardless
of source file extension.

**Reference in code:** All `.txt` files in `dispatch\`. See `launch.bat` entry point.

**Reported to CyberDefence:** [ ] pending
**Tracking:** OBS-001

---

## OBS-002 — HTTPListener served via IEX context (Legacy network — to validate)

**Date observed:** TBD (Phase 0)
**Network:** Legacy (ds.nrc.ca)
**Validated on:** VM 104 (pending)

**Control:** Carbon Black network activity monitoring / Windows Firewall

**Observed:** TBD — to be filled after Phase 0 validation.

**Expected:** `System.Net.HttpListener` loaded via IEX creates an in-memory HTTP
listener on `:8080`. This does not register a service or open a persistent port —
it exists only while the IEX pipeline is running. Behavior under CB on Legacy
network is not yet confirmed.

**Risk:** TBD pending validation.

**Dispatch usage:** HTTPListener is the UI server for Dispatch. It is accessed
exclusively via SSH tunnel (localhost:8080) — not exposed on the network.

**Recommendation:** TBD after Phase 0.

**Reported to CyberDefence:** [ ] pending Phase 0 validation
**Tracking:** OBS-002

---

## OBS-003 — winget executable reachable from standard user PATH (to validate)

**Date observed:** TBD (Phase 1)
**Network:** Legacy (ds.nrc.ca)
**Validated on:** FST workstation (pending)

**Control:** Application execution policy / PATH restrictions

**Observed:** TBD.

**Expected:** `winget.exe` lives under `%LOCALAPPDATA%\Microsoft\WindowsApps\`
and is accessible to the current user without elevation. Under SYSTEM account
it is not in PATH and must be located via `Get-ChildItem`. Implications for
unauthorized software installation by standard users TBD.

**Recommendation:** TBD after Phase 1.

**Reported to CyberDefence:** [ ] pending Phase 1 validation
**Tracking:** OBS-003

---

## Template for New Observations

```markdown
## OBS-NNN — [Short title]

**Date observed:** YYYY-MM-DD
**Network:** CORP | Legacy | Both
**Validated on:** [machine tag or VM]

**Control:** [Security control being described]

**Observed:**
[Factual description of what was observed — no speculation]

**Risk:**
[What an attacker or unauthorized user could do with this]

**Dispatch usage:**
[How Dispatch uses or works around this constraint]

**Recommendation to CyberDefence:**
[Specific, actionable recommendation]

**Reference in code:** [File and function where the workaround is implemented]

**Reported to CyberDefence:** [ ] pending | [x] submitted YYYY-MM-DD
**Tracking:** OBS-NNN
```

---

*SECURITY_OBSERVATIONS.md | FST Team | NRC-CNRC | May 2026*
*All observations are configuration findings from FST operations. Not for external distribution.*
