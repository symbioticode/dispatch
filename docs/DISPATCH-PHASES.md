# Dispatch — Phases and Go/NoGo Gates

**FST Team — NRC-CNRC**
Version 1.0 | May 2026 | Internal use only

---

## Phase Status Overview

| Phase | Name | Target | Status |
|---|---|---|---|
| 0 | Foundation | VM 104 (lab) | 🟡 In progress |
| 1 | Single app, single machine | FST workstation | ⬜ Pending Phase 0 |
| 2 | Multi-app catalog + first prod | Real NRC endpoint | ⬜ Pending Phase 1 |
| 3 | Team rollout | 3+ FST technicians | ⬜ Pending Phase 2 |
| 4 | Hardening + security docs | CyberDefence submission | ⬜ Pending Phase 3 |
| 5 | Win32 / enterprise apps | Python, Autodesk, NI | ⬜ Stretch goal |

---

## Phase 0 — Foundation

**Goal:** Validate that the core execution model works on a controlled Win11 VM
before touching any production endpoint.

**Target machine:** VM 104 (`dispatch-win11-uefi`) — OVMF/GPT, Win11 23H2,
domain `ds.nrc.ca` (Legacy network), 4c/8G/60G.

**Infrastructure complete:**
- ✅ VM 104 created and Windows 11 installed
- ✅ Backup created, template VM 105 available
- ✅ Dispatch repo initialized on netpulse-vm, pushed to GitLab

### Tasks

- [ ] Join VM 104 to `ds.nrc.ca` domain with a tech admin account
- [ ] Enable SSH on VM 104 (OpenSSH server, Windows optional feature)
- [ ] Confirm `xcopy` from netpulse-vm to `\\VM104\C$\support\` using domain credentials
- [ ] Stage `diag.txt` on VM 104 via xcopy
- [ ] Confirm `Get-Content diag.txt -Raw | Invoke-Expression` executes without alert
- [ ] Confirm `System.Net.HttpListener` loads and serves a static response via IEX
- [ ] Confirm `ssh.exe` tunnel from netpulse-vm → VM 104 → browser at localhost:8080
- [ ] Run `diag.txt` on VM 104, capture HTML report
- [ ] Emit first D-SIG signal (`dsig.json`) from the diagnostic run
- [ ] Commit report + signal to GitLab under `reports/VM104/`

### Go criteria

All three must be true to advance to Phase 1:

1. IEX pipeline (`Get-Content *.txt | IEX`) executes on VM 104 without CB or Trellix alert
2. HTTPListener serves content at `localhost:8080` via SSH tunnel, visible in tech browser
3. First `dsig.json` generated with valid structure and `reach` score > 0

### NoGo actions

| Blocker | Action |
|---|---|
| CB blocks IEX on Legacy | Document as OBS-002. Evaluate signed PS module wrapper or named pipe IPC. Do not advance to Phase 1 until resolved. |
| HTTPListener blocked | Evaluate WebSockets or file-based polling as alternative UI channel. Document as OBS-003. |
| Domain join fails on VM 104 | Escalate to NRC Infrastructure Team. Use local admin account as fallback for Phase 0 validation only. |
| SSH not available on VM 104 | Install OpenSSH server manually via Windows optional features. |

### Phase 0 deliverables

- `reports/VM104/dsig.json` — first signal
- `reports/VM104/FST_Diag_{timestamp}.html` — diagnostic report
- Updated `SECURITY_OBSERVATIONS.md` with any new OBS entries

---

## Phase 1 — Single App, Single Machine

**Goal:** Deploy MS Clock end-to-end from the Dispatch UI on the FST tech's own
workstation. First real deployment on a domain-joined, CB-active machine.

**Target machine:** FST Windows workstation (tech's own, domain `ds.nrc.ca`).
BeyondTrust session open as fallback throughout.

**Prerequisite:** Phase 0 GO ✓

### Tasks

**server.txt — HTTPListener + UI:**
- [ ] HTTPListener serving static HTML on `:8080`
- [ ] JSON REST API: `GET /catalog`, `POST /deploy`, `GET /status/{jobid}`
- [ ] UI v0.1: machine tag input, app dropdown (catalog), Deploy button, live log pane

**catalog.json:**
- [ ] MS Clock entry: `Microsoft.WindowsAlarms`, store ID `9WZDNCRFJ3PR`,
      method chain `[appx-staged, winget, re-register]`

**deploy.txt — orchestrator:**
- [ ] Step 1: reach check via PsExec (populate `reach` dimension)
- [ ] Step 2: xcopy MSIX + scripts to target
- [ ] Step 3: 3-method install chain (appx-staged → winget → re-register)
- [ ] Step 4: verify via `Get-AppxPackage -AllUsers`
- [ ] Step 5: provision via `Add-AppxProvisionedPackage`
- [ ] Step 6: `Compute-DSigScore` — populate all 4 dimensions, emit `dsig.json`
- [ ] Step 7: generate HTML report to `C:\Windows\TEMP\`

**Validation:**
- [ ] Full flow test on VM 104 (lab) before touching FST workstation
- [ ] Deployment on FST workstation with BeyondTrust session open
- [ ] Verify app functional post-install (Focus sessions working for MS Clock)

### Go criteria

1. MS Clock deploys on FST workstation without manual PS intervention beyond
   opening the BeyondTrust/RDP session
2. D-SIG signal saved: score, label (`GOOD` or `EXCELLENT`), trend (`STABLE`)
3. HTML report readable and accurate (version before/after, method used)

### NoGo actions

| Blocker | Action |
|---|---|
| `Add-AppxPackage` fails under admin account | Confirm BeyondTrust context is user-context, not SYSTEM. If SYSTEM: use `-u` flag with PsExec instead of `-s`. |
| winget fallback fails | Check winget PATH via `Get-ChildItem`. Document method as blocked in D-SIG `cb_blocked_methods`. |
| D-SIG score < 35 after successful install | Review dimension weights. Check coverage step. Do not advance until score reflects reality. |

### Phase 1 deliverables

- `server.txt` v1 — functional HTTPListener + UI
- `deploy.txt` v1 — 3-method chain + D-SIG emitter
- `catalog.json` v1 — MS Clock entry
- `reports/{FST_WORKSTATION}/dsig.json`
- `reports/{FST_WORKSTATION}/FST_App_{timestamp}.html`

---

## Phase 2 — Multi-App Catalog + First Prod Endpoint

**Goal:** Five apps in catalog. D-SIG trend computable across multiple cycles.
First deployment on a real client endpoint with tech physically present.

**Prerequisite:** Phase 1 GO ✓

### Catalog v1 target apps

| # | App ID | Name | Method | Status |
|---|---|---|---|---|
| 1 | `Microsoft.WindowsAlarms` | MS Clock | appx-staged | Validated ✓ |
| 2 | `Microsoft.WindowsNotepad` | Notepad Modern | appx-staged | Pending |
| 3 | `Microsoft.WindowsTerminal` | Windows Terminal | appx-staged | Pending |
| 4 | `Microsoft.PowerToys` | PowerToys | winget | Pending |
| 5 | TBD | Python 3.x or 7-Zip | winget / MSI | Pending |

### Tasks

**Catalog + packages:**
- [ ] Download MSIX for apps 2–4 via `winget download` on tech workstation
- [ ] Stage to `packages/` with correct folder structure per app
- [ ] Add entries to `catalog.json` with method chains

**D-SIG history:**
- [ ] One `dsig_{timestamp}.json` per deployment cycle per machine
- [ ] Trend computation: `d(score)/dt` over last 3 cycles
  - IMPROVING: score increasing each cycle
  - STABLE: variance < 10 pts over 3 cycles
  - DEGRADING: score decreasing each cycle
  - CRITICAL_FALL: drop > 30 pts in one cycle
- [ ] `baseline_cycles` counter incremented on each successful same-method deployment

**Dashboard:**
- [ ] Grid view: all machines with current D-SIG score, label, trend, last-updated
- [ ] Per-machine detail: deployment history, method used, CB-blocked methods

**First prod deployment:**
- [ ] Identify target endpoint with client consent
- [ ] Tech physically present + BeyondTrust session open
- [ ] Document everything that fails (method, error, CB/GPO context)

### Go criteria

1. 3+ apps deployable from UI without manual PS intervention
2. D-SIG trend computable after 3 cycles on at least one machine
3. At least one successful deployment on a real client endpoint

### NoGo actions

| Blocker | Action |
|---|---|
| Fewer than 3 apps automatable | Reassess method chains. Focus on highest-value apps. Do not roll out to team until 3 reliable apps exist. |
| Trend computation inaccurate | Review scoring algorithm. Validate against known deployment history before Phase 3. |

### Phase 2 deliverables

- `catalog.json` v2 — 5 apps
- `deploy.txt` v2 — trend computation + history
- `server.txt` v2 — dashboard grid view
- D-SIG history for all deployed machines

---

## Phase 3 — Team Rollout

**Goal:** 3+ FST technicians using Dispatch independently. Prusik pattern
(multi-node convergence) detectable on the dashboard.

**Prerequisite:** Phase 2 GO ✓

### Tasks

- [ ] Package `dispatch\` as self-contained ZIP — no installer, no registry
- [ ] Write `SETUP.md` — 5-step setup for a new node
- [ ] Test: xcopy ZIP to second FST machine → operational in < 5 minutes
- [ ] `source_id` field in D-SIG signal identifies which node made the deployment
- [ ] Multi-node convergence detection: if 2+ nodes report CRITICAL_FALL on the
      same machine within 24h → dashboard flags "policy change suspected"
- [ ] Per-tech deployment log: who deployed what, when, from which node
- [ ] GitLab sync: all D-SIG JSON signals pushed automatically after each deployment

### Go criteria

1. Second FST tech deploys an app successfully from their own machine
2. Prusik pattern detectable: 2 nodes, same machine, correlated score change visible
3. GitLab sync operational — D-SIG history available in repo within 1 minute of deployment

---

## Phase 4 — Hardening + Security Documentation

**Goal:** All workarounds documented. CyberDefence notified. D-SIG degrades
automatically when environment changes.

**Prerequisite:** Phase 3 GO ✓

### Tasks

- [ ] `SECURITY_OBSERVATIONS.md` complete — all OBS-NNN entries filled
- [ ] Submit to CyberDefence — formal configuration observation (not vulnerability report)
- [ ] Method fallback detection — if last known good method fails → force CRITICAL_FALL
- [ ] `cb_blocked_methods` field populated and updated per machine
- [ ] TTL enforcement — signals > 7 days shown as STALE / UNKNOWN
- [ ] Code audit: zero undocumented workarounds

### Go criteria

1. All workarounds have OBS-NNN references at point of use in the code
2. Observations submitted to CyberDefence
3. D-SIG degrades automatically when a method stops working (tested on VM 104)

---

## Phase 5 — Win32 / Enterprise Apps (Stretch)

**Goal:** Extend Dispatch to Python, Docker Desktop, and enterprise installers
cached locally (Autodesk, NI LabVIEW).

**Prerequisite:** Phase 4 GO ✓ (or parallel, with Phase 2 GO as minimum)

### Tasks

- [ ] Win32 method chain: `winget` → `msiexec /qn` → pre-staged installer
- [ ] SMB cache integration: check `/srv/dispatch-cache/` before any network download
- [ ] Test Python 3.x silent install on prod endpoint
- [ ] Test 7-Zip (simplest Win32 baseline for method chain validation)
- [ ] Enterprise cache: document intake procedure for client-provided installers
      (Autodesk, NI — client downloads, FST caches, Dispatch deploys)
- [ ] D-SIG coverage dimension adapted for Win32:
      `coverage` → `path-available` (app in system PATH or known install location)

### Go criteria

Python 3.x installs silently on a prod endpoint from Dispatch UI without any
manual step beyond initiating the deployment. D-SIG signal produced with
correct Win32 dimensions.

---

## Decision Log

| Date | Decision | Rationale |
|---|---|---|
| 2026-05-05 | Ghost image approach abandoned | MBR/UEFI mismatch — VM 104 clean install from ISO preferred |
| 2026-05-05 | VM 103 (SeaBIOS) scrapped | VM 104 (OVMF/GPT) is the validated path |
| 2026-05-05 | Claude Code on netpulse-vm, no CC on Win11 target | Target is passive — no agent on endpoints |
| 2026-05-05 | GitLab NRC (not GitHub) | Code contains security observations — stays on NRC infrastructure |
| 2026-05-05 | Code to CORP standard from day one | Legacy→CORP migration must be painless |
| 2026-05-05 | No session YAML for Dispatch | Ops tool, not R&D project — `git commit + push` is sufficient |

---

*DISPATCH-PHASES.md | FST Team | NRC-CNRC | May 2026*
