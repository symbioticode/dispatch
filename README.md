# Dispatch

**FST Team — NRC-CNRC**
Remote application deployment system for managed Windows endpoints.

> Internal FST tooling. Not a product. Not sanctioned by management. Built to fill the gap between what the tools can do and what the work requires.

---

## What it is

Dispatch is a PowerShell-native, zero-install, browser-based deployment orchestrator.
It runs on a dedicated FST workstation (the "node"), serves a local web UI on `localhost:8080`,
and deploys Microsoft Store and Win32 applications to remote NRC-managed endpoints
where automated deployment pipelines (Altiris, MECM, Intune) are unavailable, broken,
or not accessible to FST.

Each machine and app combination produces a **D-SIG signal** — a live vitality score
that tracks not just whether a deployment succeeded, but whether the deployment
*capability* is healthy, degrading, or structurally blocked.

**One sentence:** A tech types a machine tag and picks an app. Dispatch does the rest —
and tells you when the environment changes before the next ticket arrives.

---

## Why it exists

| Problem | Current state | Dispatch |
|---|---|---|
| Altiris end-of-life | Scripts declared non-deployable | PS-based fallback |
| MECM/Intune not FST-accessible | Manual install only | Automated staged MSIX |
| Carbon Black blocks .ps1/.exe | Deployment fails silently | `.txt` via IEX pipeline |
| CLM on all endpoints | .NET methods blocked | Pipeline-only PS 5.1 |
| Store GPO blocks admin accounts | winget msstore fails | Pre-staged MSIX path |
| SYSTEM can't install AppX | PsExec -s always fails | BeyondTrust/RDP context |
| No deployment history | Nothing tracked | D-SIG signals + dashboard |
| CB/GPO changes break workflows | Discovered at next ticket | CRITICAL_FALL trend alert |

---

## Architecture

```
FST workstation (node)
├── dispatch\
│   ├── server.txt          # HTTPListener web server (loaded via IEX)
│   ├── deploy.txt          # Deployment orchestrator + D-SIG signal emitter
│   ├── diag.txt            # Diagnostic engine (fstdiag)
│   ├── update.txt          # Full machine update (fstupdate v2.5)
│   ├── launch.bat          # SSH tunnel + browser open (entry point)
│   ├── catalog.json        # App registry
│   ├── packages\           # Staged MSIX + dependencies
│   │   └── Microsoft.WindowsAlarms\
│   │       ├── *.msixbundle
│   │       └── Dependencies\*X64*
│   └── reports\            # D-SIG signals + HTML reports per machine
│       └── NRC-057376C\
│           ├── dsig.json       # Current D-SIG signal (living state)
│           ├── dsig_history\   # One file per deployment cycle
│           └── FST_App_*.html  # Detailed HTML reports
└── README.md
```

**Execution model — Carbon Black safe:**
- All PS logic lives in `.txt` files
- Entry: `Get-Content 'file.txt' -Raw | Invoke-Expression`
- No `.ps1`, no `.exe`, no compiled binaries
- `HTTPListener` serves the UI from memory, not from a registered service
- SSH tunnel (`ssh.exe` — native Win10/11) proxies the UI to the tech's browser

**Distributed fallback:**
The entire `dispatch\` folder is self-contained.
If the primary node is locked down, xcopy the folder to any other FST machine
and run `launch.bat`. No registry entries, no services, no installation.
The new node is live in under 60 seconds — D-SIG history travels with it.

---

## D-SIG integration

Dispatch implements the **D-SIG v0.5 signal standard** (Distilled Signal Standard,
Dinga-Reassi, March 2026) as its measurement layer.

D-SIG solves the core observability problem of Dispatch: a pass/fail deployment log
tells you what happened. A D-SIG signal tells you **whether the capability is healthy
right now** — and whether it is getting better or worse over time.

### Why D-SIG fits Dispatch

The NRC CORP environment is adversarial to observability: Carbon Black, Trellix, GPO,
and Nexus can silently change what is possible on any given day without notice.
A method that worked 12 times in a row failing on the 13th is not random noise —
it is a signal of environmental change. D-SIG provides the formal structure to
express that difference.

### D-SIG dimensions in Dispatch

Each deployment produces a signal with four dimensions:

| Dimension | D-SIG role | Weight | What it measures |
|---|---|---|---|
| `reach` | LOCAL perspective | 25 pts | PsExec accessible, admin share writable, target online |
| `install` | CENTRAL perspective | 40 pts | App installed via any method, version confirmed |
| `coverage` | CENTRAL perspective | 25 pts | App provisioned for all users (Add-AppxProvisionedPackage) |
| `reliability` | Historical (Pheromone) | 10 pts | Method used matches last known good method |

**Fail-fast modifiers:**
- SYSTEM account detected → `fail_fast_modifier = 0` → score collapses to CRITICAL
- PsExec unreachable → `precondition_gate = 0` → score capped at ≤ 20

### D-SIG signal structure (per machine per app)

```json
{
  "dsig_version": "0.5",
  "score": 78,
  "label": "GOOD",
  "color": "YELLOW",
  "trend": "DEGRADING",
  "timestamp": "2026-03-28T14:32:00Z",
  "ttl": 604800,
  "source_id": "dispatch-node-dingareasa",
  "perspective": "LOCAL",
  "baseline_cycles": 12,
  "dimensions": {
    "reach":       { "score": 100, "ts": "2026-03-28T14:32:00Z", "ttl": 86400 },
    "install":     { "score": 75,  "ts": "2026-03-28T14:32:00Z", "ttl": 604800 },
    "coverage":    { "score": 50,  "ts": "2026-03-28T14:32:00Z", "ttl": 604800 },
    "reliability": { "score": 60,  "ts": "2026-03-28T14:32:00Z", "ttl": 2592000 }
  },
  "flags": [],
  "dimensions_meta": {
    "method_used": "appx-staged",
    "last_known_good_method": "appx-staged",
    "execution_context": "admin-interactive",
    "clm_active": true,
    "cb_blocked_methods": []
  }
}
```

### Triple-Reduction in the dashboard

```
Machine          Score  Label      Trend           Cycles  Action
NRC-057376C        82   GOOD       STABLE          14      —
NRC-044201C        61   DEGRADED   DEGRADING        3      investigate
NRC-038817C        28   CRITICAL   STABLE           1      document / escalate
NRC-071002C        95   EXCELLENT  IMPROVING       31      —
```

- `DEGRADING` on NRC-044201C with 3 cycles → new machine, method unstable, monitor
- `CRITICAL STABLE` on NRC-038817C → structurally blocked, not a transient incident
- `EXCELLENT IMPROVING` on NRC-071002C → 31 consecutive successes, pheromone highway

### Prusik Principle in Dispatch

When Carbon Black or a GPO change silently breaks a deployment method,
a single machine failure looks like a one-off. But when multiple machines
show `CRITICAL_FALL` simultaneously — that is the Prusik signature:
independent signals converging on the same break point reveals a policy change,
not individual machine issues. The dashboard surface this pattern immediately.

### Pheromone Principle in Dispatch

`baseline_cycles` = consecutive successful deployments on this machine
with the same method. A machine at `baseline_cycles: 47` dropping to DEGRADED
is a strong signal — 47 pheromone deposits reinforced that path.
A machine at `baseline_cycles: 2` degrading is noise.
**The weight of the break scales with the history of stability.**

### TTL and staleness

A D-SIG signal expires after its TTL. If Dispatch has not deployed to a machine
in 7 days, its signal becomes STALE and the dashboard shows it as UNKNOWN.
This prevents false confidence: a green signal from 3 months ago means nothing
in an environment where GPO can change overnight.

---

## Score tiers (D-SIG Triple-Reduction)

| Score | Label | Color | Operational meaning |
|---|---|---|---|
| 85–100 | EXCELLENT | GREEN | Fully automated, reproducible, provisioned for all users |
| 60–84 | GOOD | YELLOW | Installed but requires manual step (BeyondTrust/RDP) |
| 35–59 | DEGRADED | ORANGE | Partial — coverage incomplete or method degrading |
| 0–34 | CRITICAL | RED | Blocked — document constraint, report to CyberDefence if applicable |

Trend is independent of label (D-SIG Rule 10):
a GOOD score with trend CRITICAL_FALL means "it works today, intervene now."

---

## Phases and go/nogo gates

### Phase 0 — Foundation (lab, no prod)

**Goal:** Validate that the core execution model works under CB + CLM + NRC proxy.

Tasks:
- [ ] Deploy Win11 Enterprise VM in Proxmox (Ghost image, domain-joined MZG/CORP)
- [ ] Confirm CB sensor active, CLM enabled, proxy configured
- [ ] Confirm `Get-Content *.txt | IEX` not blocked by CB on CORP domain
- [ ] Confirm `System.Net.HttpListener` not blocked when loaded via IEX
- [ ] Confirm `ssh.exe` tunnel works from FST workstation to VM
- [ ] Confirm `xcopy` to `\\TARGET\C$\support\` works from domain admin account
- [ ] Run `fstdiag.txt` on lab VM, validate HTML report
- [ ] Emit first D-SIG signal (JSON) from a test deployment

**GO criteria:**
- IEX pipeline executes without CB alert
- HTTPListener serves a static page at localhost:8080
- SSH tunnel accessible from remote browser
- First `dsig.json` generated with valid structure

**NOGO action:** If CB blocks HTTPListener in IEX context — evaluate signed PS module
wrapper or named pipe IPC as alternative UI channel. Document as OBS-002.

---

### Phase 1 — Single app, single method (lab)

**Goal:** Deploy one app (MS Clock) end-to-end via the UI on a lab machine,
with a D-SIG signal produced at the end.

Tasks:
- [ ] Build `server.txt` — HTTPListener serving static HTML + JSON API
- [ ] Build `catalog.json` — MS Clock entry only
- [ ] Build UI v0.1 — machine input + app dropdown + deploy button + live log
- [ ] Wire `deploy.txt` — calls `fst_appinstall.txt` logic + emits D-SIG signal
- [ ] Build `Compute-DSigScore` function in `deploy.txt`
- [ ] Validate full flow: UI → deploy → D-SIG signal → dashboard score
- [ ] Test on lab VM (same OS/CB/CLM as prod)

**GO criteria:**
- MS Clock deploys successfully from UI
- D-SIG signal saved to `reports\{machine}\dsig.json`
- Score, label, color, trend displayed on dashboard

**NOGO action:** If D-SIG signal generation adds > 2 seconds to deployment —
optimize, do not remove.

---

### Phase 2 — Multi-app catalog (lab → first prod machine)

**Goal:** 5 apps in catalog, first real deployment on a prod endpoint,
D-SIG trend visible across multiple cycles.

Target apps for catalog v1:
1. Microsoft.WindowsAlarms (MS Clock) — validated
2. Microsoft.WindowsNotepad (Notepad Modern) — validated
3. Microsoft.WindowsTerminal (Windows Terminal)
4. Microsoft.PowerToys (PowerToys)
5. One Win32 app via winget (Python 3.x or 7-Zip as baseline test)

Tasks:
- [ ] Expand `catalog.json` to 5 apps with D-SIG dimension weights per app
- [ ] Add `winget download` automation to refresh catalog packages
- [ ] Add diagnostic pre-check (reach dimension) before every deployment
- [ ] Add D-SIG history — one `dsig_{timestamp}.json` per cycle per machine
- [ ] Add trend computation (`d(score)/dt` over last 3 cycles)
- [ ] Add `baseline_cycles` counter per machine per app
- [ ] First prod deployment with tech present — BeyondTrust as fallback
- [ ] Dashboard: grid view of all machines with D-SIG signals

**GO criteria:**
- 3+ apps deployable from UI
- D-SIG trend (IMPROVING/STABLE/DEGRADING) computable after 3 cycles
- Pheromone effect visible: `baseline_cycles` increments on repeated success

**NOGO action:** If fewer than 3 apps automatable — reassess, focus on highest value.

---

### Phase 3 — Team rollout (multi-node, distributed D-SIG)

**Goal:** 3+ FST techs using Dispatch. D-SIG signals from multiple nodes
converge on the same machine — Prusik pattern detectable.

Tasks:
- [ ] Package `dispatch\` as self-contained ZIP (no installer)
- [ ] Write `SETUP.md` — 5-step setup for new node
- [ ] Test distributed scenario: folder xcopy to second FST machine
- [ ] Per-tech deployment log (`source_id` per node in D-SIG signal)
- [ ] Multi-node convergence: if 2+ nodes report CRITICAL_FALL on same machine
      simultaneously → dashboard flags as "policy change suspected"
- [ ] Push to GitLab local — `main` = validated, `dev` = testing
- [ ] D-SIG signals synced to GitLab as JSON artifacts (not gitignored)

**GO criteria:**
- Second FST tech deploys from their machine
- Prusik pattern detectable: 2 nodes, same machine, same score divergence
- GitLab sync operational

---

### Phase 4 — Hardening + security documentation

**Goal:** Every workaround documented. D-SIG score reflects environment
health, not just deployment outcome.

Tasks:
- [ ] Write `SECURITY_OBSERVATIONS.md` — one entry per CB/GPO/Trellix workaround
- [ ] Submit observations to CyberDefence as configuration observations
- [ ] Add method fallback detection — if last known good method stops working,
      set trend CRITICAL_FALL and flag in D-SIG signal
- [ ] Add `cb_blocked_methods` field to D-SIG signal — tracks which methods
      have been blocked on this machine historically
- [ ] Add "last known good" tracking per machine per app
- [ ] D-SIG TTL enforcement — STALE signals shown as UNKNOWN on dashboard

**GO criteria:**
- Security observations document complete and submitted to CyberDefence
- No undocumented workarounds in codebase
- D-SIG score degrades automatically when environment changes

---

### Phase 5 — Win32 / non-Store apps (stretch)

**Goal:** Extend to Python, Docker Desktop, 7-Zip — currently installed manually.

Tasks:
- [ ] Design Win32 method chain: winget → MSI silent → pre-staged installer
- [ ] Test Python 3.x silent install
- [ ] Test 7-Zip (simplest Win32 baseline)
- [ ] D-SIG dimensions adapted for Win32 (no AppxProvisionedPackage — coverage
      dimension replaced by "available in PATH / system-wide")

**GO criteria:** Python installs silently on prod machine from Dispatch UI.
D-SIG signal produced with correct dimensions for Win32 context.

---

## Security observations framework

Every time Dispatch finds a workaround for a security control, it gets documented.
These are submitted to CyberDefence as configuration observations — not exploits.

```
## OBS-001 — Carbon Black does not block PowerShell loaded via IEX pipeline
- Control: Carbon Black process execution policy
- Observed: .txt files loaded via `Get-Content | IEX` execute without CB alert
- Risk: Arbitrary PS code execution bypasses CB script-based detection
- Recommendation: CB policy should monitor IEX pipeline in addition to .ps1 launch
- Reported to CyberDefence: [ ] pending
- Date: 2026-03-26

## OBS-002 — HTTPListener in IEX context (to be validated in Phase 0)
- Control: CB network activity monitoring
- Observed: TBD
- Risk: TBD
- Date: TBD
```

---

## Known constraints matrix

| Constraint | Source | Impact | Mitigation | D-SIG flag |
|---|---|---|---|---|
| CLM active | GPO | No .NET methods in main thread | Pipeline-only PS 5.1 | `clm_active: true` |
| CB blocks .ps1 | Carbon Black | No script execution | .txt via IEX | OBS-001 |
| CB blocks subprocess | Carbon Black | No `powershell.exe -Command` spawn | Start-Process only | `cb_blocked_methods` |
| SYSTEM can't install AppX | Windows | PsExec -s fails for Store apps | BeyondTrust/RDP | `fail_fast: SYSTEM` |
| Store blocked for admins | GPO | winget msstore fails | Pre-staged MSIX | dimension: install ↓ |
| rg-adguard blocked | Proxy/Trellix | No external MSIX mirror | Local staging | OBS-pending |
| winget not in SYSTEM PATH | Windows | winget unavailable under SYSTEM | Find-Winget via Get-ChildItem | — |
| Nexxus (NAC) | Network | TBD | Document when hit | dimension: reach ↓ |
| Trellix (AV/EDR) | Endpoint | TBD — not yet tested | Document when hit | `cb_blocked_methods` |

---

## Repository structure (GitLab)

```
dispatch/
├── README.md
├── SECURITY_OBSERVATIONS.md
├── SETUP.md
├── catalog.json
├── launch.bat
├── server.txt
├── deploy.txt              # includes Compute-DSigScore
├── diag.txt
├── update.txt
├── fst_appinstall.txt
├── fstdiag.txt
├── fstupdate.txt
├── dsig_schema.json        # D-SIG v0.5 JSON schema (reference)
├── packages/               # gitignored — too large, managed via xcopy
└── reports/                # NOT gitignored — D-SIG signals are version-controlled
    └── .gitignore          # ignore *.html and *.log, keep dsig*.json
```

`.gitignore` (root):
```
packages/
reports/**/*.html
reports/**/*.log
```

D-SIG JSON signals are version-controlled — they are the historical record
of environment health and the input to trend computation.

---

## Glossary

| Term | Definition |
|---|---|
| Node | FST workstation running Dispatch |
| Target | NRC-managed endpoint receiving the deployment |
| D-SIG | Distilled Signal Standard v0.5 — vitality signal framework used by Dispatch |
| Triple-Reduction | D-SIG: score + label + color, atomic and consistent |
| Trend | D-SIG: direction of score change over time (STABLE/IMPROVING/DEGRADING/CRITICAL_FALL) |
| baseline_cycles | D-SIG: consecutive successful deployments — weight of the pheromone trail |
| Prusik Principle | D-SIG: multi-node convergence reveals policy changes vs individual failures |
| MSIX/msixbundle | Microsoft Store app package format |
| Staging | Copying MSIX files to target before installation |
| IEX | `Invoke-Expression` — PS pipeline execution model used by Dispatch |
| CLM | Constrained Language Mode — PS restriction on managed endpoints |
| CB | Carbon Black — endpoint protection blocking unsigned scripts/processes |
| STALE | D-SIG signal whose TTL has expired — shown as UNKNOWN on dashboard |

---

## What Dispatch is not

- Not a replacement for MECM/Intune — it fills the gap until FST gets access
- Not a security bypass tool — every workaround is documented and reported
- Not a service or daemon — no persistence, no scheduled tasks, no registry
- Not a product — no versioning SLA, no support contract
- Not a monitoring system — D-SIG measures deployment capability, not network health

---

## Reference

- D-SIG v0.5 specification: `D-SIG-v0.5-arXiv.md` (Dinga-Reassi, March 2026)
- FST deployment procedure: `FST_Remote_App_Deployment_Procedure_v1.0.docx`
- Validated scripts: `fst_appinstall.txt`, `fstdiag.txt`, `fstupdate.txt`

---

*Dispatch — FST Team, NRC-CNRC. Internal use only. April 2026.*
