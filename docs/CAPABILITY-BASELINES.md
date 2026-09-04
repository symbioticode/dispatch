# Dispatch capability baselines

## Purpose

This protocol measures whether the execution capabilities required by Dispatch remain
available as a machine moves through progressively managed NRC network/domain tiers.
It is distinct from `BASELINE.md`, which describes the development workstation itself.

The same CB-safe probe is executed at every tier:

```powershell
Get-Content .\scripts\lab-vm\capability-probe.txt -Raw | Invoke-Expression
```

Unverified capabilities are recorded as unknown or not applicable. In particular,
PsExec is not tested by looping dispatch-01 onto itself.

## Tiers

| Baseline | Environment | Status |
|---|---|---|
| 0 | `dispatch-01`, WORKGROUP, off-domain | Captured 2026-09-03 |
| 1 | `ds.nrc.ca` (Legacy) | Waiting for an operator node/access |
| 2 | `res.nrc.gc.ca` | Waiting for access |
| 3 | `corp.nrc.gc.ca` | Waiting for access |

## Comparison log

| Tier | Date | Key probe result | Difference from previous tier |
|---|---|---|---|
| 0 | 2026-09-03 | FullLanguage; IEX and localhost HTTPListener work; CB names not detected (limited confidence); winget/msstore reachable; PsExec N/A | Initial observation; no predecessor |
| 1 | Pending | Pending | Pending |
| 2 | Pending | Pending | Pending |
| 3 | Pending | Pending | Pending |

## Interpretation rules

- `sensorPresent=false` means only that the named services/processes queried by the
  probe were not detected. It does not prove that no EDR product is installed.
- Successful JSON completion proves that this `.txt` executed through IEX for that
  run. It does not predict behavior under another domain policy.
- HTTPListener, winget Store access and proxy reachability are observations tied to the
  timestamp and execution identity in the snapshot.
- `psexec.notApplicableHere=true` remains expected until a separate operator node can
  test a real node-to-target path.
- Each later snapshot must preserve raw errors rather than converting an unknown into
  a pass or failure by inference.
