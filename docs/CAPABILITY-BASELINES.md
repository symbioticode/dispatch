# Dispatch capability baselines

## Purpose

This protocol measures two independent facts that the former tier 0-3 model
combined incorrectly:

1. the domain position of the **operator** running Dispatch; and
2. the domain position of the **target** being observed.

An observation belongs to an ordered pair `operator position / target position`.
It must not be generalized to another pair. `res.nrc.gc.ca` and
`corp.nrc.gc.ca` remain pending target positions, not implied higher levels of a
single capability ladder.

The same CB-safe probe is executed at every position:

```powershell
Get-Content .\scripts\lab-vm\capability-probe.txt -Raw | Invoke-Expression
```

From an operator node, `run-capability-baseline-remote.txt` stages only that
probe and executes it through an approved PsExec path. The runner rejects IP
addresses as target identity. A runtime-only connection override may bridge
off-domain DNS gaps. Its default is DryRun.

## Two-axis observation matrix

| Operator position | Target position | Evidence | Status |
|---|---|---|---|
| WORKGROUP/off-domain (`dispatch-01`) | Same local WORKGROUP host | `fixtures/lab-vm/capability-baseline-0.expected.json` | Captured 2026-09-03 |
| WORKGROUP/off-domain (`dispatch-01`) | `ds.nrc.ca` managed endpoint | `fixtures/legacy/capability-baseline-1.expected.json` for `NRC023496` and `NRC023437` | Captured 2026-09-04 |
| `ds.nrc.ca` operator (`NRC023499`) | Same local `ds.nrc.ca` workstation | `fixtures/legacy/NRC023499-operator-capability-20260908T005654Z.expected.json` | Captured locally 2026-09-08; process identity was local `NRC023499\opencode` |
| `ds.nrc.ca` operator (`NRC023499`) | Remote `ds.nrc.ca` endpoint (`NRC023437`) | `fixtures/legacy/NRC023499-to-NRC023437-capability.expected.json` | Captured through PsExec 2026-09-08; runtime credential transport not retained |
| `ds.nrc.ca` operator (`NRC063774`) | Remote `ds.nrc.ca` endpoint (`NRC-023015`) | `fixtures/legacy/NRC063774-h25-console-deployment.expected.json` | Captured 2026-12-08; FullLanguage, IEX, loopback HttpListener on 18092, PsExec under SYSTEM, Check/Status/dry-run read-only. Position later declared WORKGROUP after a network change; reobservation required |
| Any observed operator position | `res.nrc.gc.ca` target | None | Pending access |
| Any observed operator position | `corp.nrc.gc.ca` target | None | Pending access |

The H25-001 capture above belongs to the ordered pair observed at capture time
(`ds.nrc.ca` operator / `ds.nrc.ca` target). After the session the user declared
that the operator had moved to a `WORKGROUP`/off-domain network; at the control
performed immediately afterwards the host still reported `PartOfDomain=True`,
while `NRC-023015` no longer resolved and TCP/445 was closed. Both statements are
kept as recorded: the declared position and the observed position must be
reconciled by a fresh probe before any further target action. No capability from
the `NRC063774` capture is transferred to the new position.

The historical names "baseline 0" and "baseline 1" remain in fixture names for
traceability only. They no longer mean successive universal capability tiers.

## Existing observations, relabelled without reinterpretation

| Historical label | Operator axis | Target axis | Raw observation |
|---|---|---|---|
| Baseline 0 | WORKGROUP/off-domain; interactive `NRC0\opencode` | Local `dispatch-01`, WORKGROUP/off-domain | FullLanguage; IEX and localhost HTTPListener worked; known CB names not detected with limited confidence; winget/msstore reachable; PsExec N/A. |
| Baseline 1 | WORKGROUP/off-domain `dispatch-01` | Two `ds.nrc.ca` targets; execution under SYSTEM | FullLanguage; IEX and localhost HTTPListener worked; winget not resolved under SYSTEM; known CB names not detected with limited confidence. PsExec path worked. WinHTTP proxy was configured on `NRC023496` and direct on `NRC023437`. |
| Sprint 2 local operator | Domain-joined `NRC023499`; interactive local `NRC023499\opencode` | Same local `ds.nrc.ca` workstation | FullLanguage; IEX and localhost HTTPListener worked; known CB names not detected with limited confidence; winget/msstore reachable; WinHTTP direct. This observes a domain-joined machine but not a DS user identity. |
| Sprint 2 remote path | Domain-joined `NRC023499`; interactive local operator with approved Credential Manager transport | `NRC023437`, execution under SYSTEM | PsExec quoting and result transfer worked; FullLanguage, IEX and HTTPListener worked; winget remained absent; GitLabC DNS/TCP443 worked. |

## Sprint 2 field comparison

| Field | Off-domain local operator | Off-domain operator to ds target | Domain-joined local operator | Domain-joined operator to ds target |
|---|---|---|---|---|
| Execution identity | Local `NRC0\opencode` | SYSTEM | Local `NRC023499\opencode` | SYSTEM |
| Carbon Black named checks | Not detected, limited confidence | Not detected, limited confidence | Not detected, limited confidence | Not detected, limited confidence |
| Language mode | FullLanguage | FullLanguage | FullLanguage | FullLanguage |
| IEX `.txt` | PASS | PASS | PASS | PASS |
| HTTPListener via IEX | PASS | PASS | PASS | PASS |
| winget / msstore | Present / reachable | Absent under SYSTEM | Present / reachable | Absent under SYSTEM |
| WinHTTP | Direct | Target-dependent | Direct | Direct on selected NRC023437 |
| AppX context | Interactive local user | SYSTEM | Interactive local user | SYSTEM |
| GitLabC DNS/TCP443 | PASS | Added after original capture | PASS | PASS |

No CLM or named-CB difference was observed merely from joining the operator to
the domain. In this sample, winget/msstore and AppX context continue to track the
execution identity (interactive local user versus SYSTEM) more directly than
domain membership. The important qualification is that the interactive Sprint 2
identity was local to NRC023499, not a DS user account.

## Preparation bias in the managed-target observation

Both `ds.nrc.ca` targets had already received a manual preparation pass,
including drivers, Windows patches and winget-related preparation. The capture
therefore describes those prepared machines. It is **not** evidence for the
default state immediately after reimaging.

Decision: preserve the current observation as valid prepared-target evidence,
and capture an additional freshly reimaged target baseline when such a machine
becomes available. Reimaging either validated pilot solely to manufacture that
sample is not justified. Until then, the fresh-image combination is explicitly
unknown.

## Operator-side GitLabC reachability

Read-only observation from off-domain `dispatch-01` on 2026-09-07:

- DNS resolved `gitlabc.nrc-cnrc.gc.ca` through its Azure CNAME;
- TCP/443 succeeded;
- HTTPS `/users/sign_in` returned HTTP 200;
- no GitLab remote is configured in the canonical worktree;
- an initial non-interactive fetch was diverted into Git Credential Manager and
  did not complete; a PAT-backed PowerShell API attempt followed the unresolved
  PAC proxy and a curl attempt timed out;
- a real `git fetch` then succeeded after disabling the interactive credential
  helper, supplying the approved PAT only in process memory, and bypassing the
  unreliable proxy setting for that call. GitLab `main` resolved to `87b06eb`,
  matching the canonical GitHub mirror at the time of the test.

No push or GitLab write was attempted. Git repository read authorization from
this operator position is therefore PASS; write authorization remains untested.
The non-sensitive summary is preserved in
`fixtures/lab-vm/operator-gitlabc-reachability.expected.json`.

Read-only observation from domain-joined `NRC023499` on 2026-09-08:

- DNS and TCP/443 succeeded;
- WinHTTP reported direct access; HKCU had proxy enabled but exposed neither an
  AutoConfigURL nor a proxy server, matching the off-domain interactive capture;
- a real non-interactive fetch succeeded with the PAT held only in process
  memory and the interactive credential helper disabled;
- GitLab `main` was `94768d40`, the relay-applied Sprint 1 closure commit;
- no GitLab write was attempted.

The GitLab commit tree differed byte-for-byte from local `77e26a5` in eleven
modified text files, with Git reporting complete line rewrites consistent with
relay line-ending normalization. The Sprint 2 package therefore names GitLab
`94768d40` as its required base rather than assuming the local hash is canonical.

## Interpretation rules

- `sensorPresent=false` only means the named services/processes were not found.
  It does not prove that no EDR product is installed.
- Successful JSON completion proves that the `.txt` ran through IEX for that
  observation. It does not predict behavior under another policy.
- HTTPListener, winget, Store and proxy results are tied to timestamp, operator
  position, target position and execution identity.
- Each later snapshot must preserve raw errors rather than infer a pass/failure.
- Network reachability alone is not a capability baseline.
- The frozen probe still emits `baseline=0` and marks its internal PsExec field
  N/A. Remote attribution and transport evidence come from the runner and the
  wrapper fixture; raw JSON is not silently rewritten.
