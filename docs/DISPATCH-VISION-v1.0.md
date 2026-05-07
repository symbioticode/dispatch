# Dispatch — Vision, Architecture & Roadmap

**FST Team — NRC-CNRC**
Version 1.0 | May 2026 | Internal use only

---

## 1. Problem Statement

FST technicians deploy software to NRC-managed Windows endpoints manually, one machine at a time, via RDP or BeyondTrust sessions. Every deployment is a sequence of human steps: download, stage, connect, install, verify, document. Nothing is tracked. Nothing is reproducible. When a method stops working because Carbon Black or a GPO changed overnight, the team finds out at the next ticket.

The automated pipelines that should handle this — Altiris (end-of-life), MECM, Intune — are either dead or not accessible to FST. The gap is real, permanent, and growing.

**Dispatch fills that gap.**

---

## 2. What Dispatch Is

Dispatch is a PowerShell-native, zero-install, browser-based deployment orchestrator. A technician types a machine tag, selects an application, and clicks Deploy. Dispatch handles connectivity verification, file staging, installation via the best available method, result verification, and structured logging — without a single manual step on the target machine.

**One sentence:** A tech types a machine tag and picks an app. Dispatch does the rest.

**What it is not:**
- Not a replacement for MECM/Intune — it fills the gap until FST gets proper access
- Not a security bypass tool — every constraint workaround is documented and reported
- Not a service or daemon — no persistence, no scheduled tasks, no registry entries
- Not a product — no SLA, no management approval required

---

## 3. Design Constraints

These constraints are not negotiable. Every design decision must respect them.

| Constraint | Source | Impact | Approach |
|---|---|---|---|
| Carbon Black blocks `.ps1` / `.exe` | CB endpoint protection | No direct script execution | All PS logic in `.txt` files, loaded via `Get-Content \| IEX` |
| CLM active on all managed endpoints | GPO | No .NET methods in main thread | Pipeline-only PS 5.1 constructs |
| SYSTEM cannot install AppX | Windows platform | PsExec -s always fails for Store apps | BeyondTrust / RDP with admin user account |
| Microsoft Store blocked for admins | GPO | `winget msstore` fails | Pre-staged MSIX from technician workstation |
| External MSIX mirrors blocked | NRC proxy | Cannot download from rg-adguard.net | Local staging via `winget download` |
| `winget` not in SYSTEM PATH | Windows | Unavailable under SYSTEM account | Locate via `Get-ChildItem` on WindowsApps |

**Target network:** Legacy (ds.nrc.ca). Code written for CORP constraints (CB + CLM active) from day one — migration to CORP will require no rework. What works on CORP works on Legacy; the reverse is not guaranteed.

---

## 4. Architecture

### Execution Model (Carbon Black Safe)

```
FST workstation (node)                    Target endpoint (NRC-managed)
├── dispatch\
│   ├── server.txt   ──IEX──► HTTPListener :8080 (in-memory, no service)
│   ├── deploy.txt   ──IEX──► Deployment orchestrator
│   ├── diag.txt     ──IEX──► Pre-deployment diagnostics
│   ├── catalog.json          App registry (MSIX + Win32)
│   └── packages\             Pre-staged MSIX bundles
│
└── launch.bat
    ├── ssh.exe tunnel ──────► localhost:8080 → tech browser
    └── xcopy ───────────────► \\TARGET\C$\support\fstinstall\
                                ├── *.txt (scripts)
                                ├── *.msixbundle
                                └── Dependencies\*X64*
```

All PS logic lives in `.txt` files. Entry point: `Get-Content 'file.txt' -Raw | Invoke-Expression`. No `.ps1`, no `.exe`, no compiled binaries. The HTTPListener serves the UI from memory — no registered service, no open port on the node.

### Operator Infrastructure (Lab-Office)

```
Proxmox host (132.246.106.252)
├── VM 100 — netpulse-vm (Ubuntu/NixOS)     ← Claude Code operator
│   ├── ~/dispatch/                          ← this repository
│   ├── ~/netpulse/                          ← separate project, independent CLAUDE.md
│   └── /srv/dispatch-cache/                 ← SMB cache for exotic installers
│
└── VM 104 — dispatch-win11-uefi (Win11)    ← Phase 0 target
    ├── OVMF/GPT, 4c/8G/60G
    ├── Domain: ds.nrc.ca (Legacy)
    └── Backup + template (VM 105) available

FST workstation (Windows, lab-office)       ← Phase 1+ target
    ├── Domain: ds.nrc.ca
    ├── CB sensor: status TBD on Legacy
    └── BeyondTrust available as fallback
```

### Repository Structure

```
dispatch/
├── CLAUDE.md                   # Claude Code instructions (operator)
├── README.md                   # Project overview
├── DISPATCH-VISION-v1.0.md     # This document
├── SECURITY_OBSERVATIONS.md   # CB/GPO workarounds — one entry per finding
├── catalog.json                # App registry
├── launch.bat                  # Entry point (SSH tunnel + browser)
├── server.txt                  # HTTPListener web server
├── deploy.txt                  # Deployment orchestrator
├── diag.txt                    # Diagnostic engine (fstdiag)
├── update.txt                  # Full machine update (fstupdate)
├── deploy.sh                   # GitOps sync from netpulse-vm
├── docs/
│   ├── KB-DISPATCH-001.md      # Proxmox VM creation procedure
│   └── ...
├── packages/                   # gitignored — managed via xcopy
└── reports/                    # D-SIG JSON versioned, HTML gitignored
```

---

## 5. Measurement — D-SIG Signals

Every deployment produces a structured signal, not just a pass/fail log. A D-SIG signal answers: **is this deployment capability healthy right now, and is it getting better or worse?**

### Dimensions

| Dimension | Weight | Measures |
|---|---|---|
| `reach` | 25 pts | PsExec accessible, admin share writable, target online |
| `install` | 40 pts | App installed via any available method, version confirmed |
| `coverage` | 25 pts | App provisioned for all users (Add-AppxProvisionedPackage) |
| `reliability` | 10 pts | Method used matches last known good method |

### Score Tiers

| Score | Label | Operational meaning |
|---|---|---|
| 85–100 | EXCELLENT | Fully automated, reproducible, all users covered |
| 60–84 | GOOD | Installed but required a manual step (BeyondTrust/RDP) |
| 35–59 | DEGRADED | Coverage incomplete or method degrading |
| 0–34 | CRITICAL | Blocked — document constraint, escalate if applicable |

**Trend is independent of label.** A GOOD score with trend CRITICAL_FALL means: it works today, intervene before the next ticket.

### Fail-Fast Modifiers

- SYSTEM account detected → score collapses to CRITICAL regardless of other dimensions
- PsExec unreachable → score capped at ≤ 20

---

## 6. Roadmap

### Phase 0 — Foundation (Lab, No Prod)

**Goal:** Validate the core execution model on VM 104 (Win11, OVMF/GPT, Legacy domain).

**Status:** VM 104 operational ✓. Domain join and IEX pipeline validation pending.

Tasks:
- [ ] Join VM 104 to ds.nrc.ca domain
- [ ] Confirm `Get-Content *.txt | IEX` executes without CB alert (Legacy)
- [ ] Confirm `System.Net.HttpListener` loads via IEX
- [ ] Confirm `ssh.exe` tunnel from netpulse-vm to VM 104 (localhost:8080)
- [ ] Confirm `xcopy` from netpulse-vm to `\\VM104\C$\support\` via domain admin credentials
- [ ] Run `diag.txt` on VM 104, validate HTML report output
- [ ] Emit first D-SIG signal (JSON) from a test deployment

**GO criteria:**
- IEX pipeline executes without error or security alert
- HTTPListener serves a static page at localhost:8080 via SSH tunnel
- First `dsig.json` generated with valid structure

**NOGO action:** If HTTPListener is blocked in IEX context → evaluate named pipe IPC as alternative UI channel. Document as OBS-002.

---

### Phase 1 — Single App, Single Machine (Lab → FST Workstation)

**Goal:** Deploy MS Clock end-to-end via the UI. First real deployment on the FST tech's own workstation.

Tasks:
- [ ] Build `server.txt` — HTTPListener serving HTML UI + JSON API
- [ ] Build `catalog.json` — MS Clock (9WZDNCRFJ3PR) entry only
- [ ] Build UI v0.1 — machine input, app dropdown, deploy button, live log
- [ ] Wire `deploy.txt` — 3-method chain: staged AppxPackage → winget → re-register
- [ ] Implement `Compute-DSigScore` function in `deploy.txt`
- [ ] First deployment: MS Clock on FST workstation via BeyondTrust session
- [ ] D-SIG signal saved to `reports\{machine}\dsig.json`
- [ ] HTML report generated in `C:\Windows\TEMP\`

**GO criteria:**
- MS Clock deploys successfully from the UI without manual PS intervention
- D-SIG score, label, and trend displayed on dashboard
- Report saved and readable

---

### Phase 2 — Multi-App Catalog (Lab → First Prod Endpoint)

**Goal:** Five apps in catalog, first deployment on a real client endpoint, D-SIG trend visible across multiple cycles.

Target apps:
1. Microsoft.WindowsAlarms (MS Clock) — validated ✓
2. Microsoft.WindowsNotepad (Notepad Modern)
3. Microsoft.WindowsTerminal (Windows Terminal)
4. Microsoft.PowerToys (PowerToys)
5. One Win32 app via winget — Python 3.x or 7-Zip as baseline

Tasks:
- [ ] Expand `catalog.json` to 5 apps
- [ ] Add `winget download` automation to refresh staged packages
- [ ] Add diagnostic pre-check (reach dimension) before every deployment
- [ ] Add D-SIG history — one `dsig_{timestamp}.json` per cycle per machine
- [ ] Add trend computation over last 3 cycles
- [ ] Add `baseline_cycles` counter per machine per app
- [ ] First prod deployment: tech present, BeyondTrust as fallback
- [ ] Dashboard: grid view of all machines with current D-SIG signals

**GO criteria:**
- 3+ apps deployable from UI without manual intervention
- D-SIG trend computable after 3 cycles
- At least one deployment on a real client endpoint

---

### Phase 3 — Team Rollout (Multi-Node)

**Goal:** 3+ FST technicians using Dispatch from their own workstations. D-SIG signals from multiple nodes converge — Prusik pattern detectable.

Tasks:
- [ ] Package `dispatch\` as self-contained ZIP (no installer, no registry)
- [ ] Write `SETUP.md` — 5-step setup for a new node
- [ ] Test distributed scenario: xcopy to second FST machine, full function in < 5 min
- [ ] Per-tech deployment log (`source_id` per node in D-SIG signal)
- [ ] Multi-node convergence: if 2+ nodes report CRITICAL_FALL on same machine simultaneously → dashboard flags as "policy change suspected"
- [ ] GitLab sync: D-SIG JSON signals version-controlled as deployment history

**GO criteria:**
- Second FST tech deploys from their own machine
- Prusik pattern detectable: 2 nodes, same machine, score divergence visible

---

### Phase 4 — Hardening + Security Documentation

**Goal:** Every workaround documented and submitted. D-SIG degrades automatically when environment changes.

Tasks:
- [ ] `SECURITY_OBSERVATIONS.md` complete — one OBS-NNN entry per CB/GPO/Trellix workaround
- [ ] Submit observations to CyberDefence as configuration observations (not vulnerability report)
- [ ] Method fallback detection — if last known good method stops working, force CRITICAL_FALL trend
- [ ] `cb_blocked_methods` field tracked per machine in D-SIG signal
- [ ] TTL enforcement — signals older than 7 days shown as STALE/UNKNOWN on dashboard

**GO criteria:**
- All workarounds documented with OBS-NNN references in code
- Observations submitted to CyberDefence
- No undocumented workarounds remaining in codebase

---

### Phase 5 — Win32 / Non-Store Apps (Stretch)

**Goal:** Extend beyond MSIX to Python, Docker Desktop, 7-Zip, and enterprise installers (Autodesk, NI) cached locally.

Tasks:
- [ ] Design Win32 method chain: winget → MSI silent (`msiexec /qn`) → pre-staged installer
- [ ] SMB cache integration: check `/srv/dispatch-cache/` before any network download
- [ ] Test Python 3.x silent install on prod endpoint
- [ ] Test 7-Zip (simplest Win32 baseline)
- [ ] D-SIG coverage dimension adapted for Win32 (no AppxProvisionedPackage — replaced by "available in PATH / system-wide")
- [ ] Document which Win32 apps are CB-safe to install silently

**GO criteria:** Python installs silently on a prod endpoint from the Dispatch UI. D-SIG signal produced with correct Win32 dimensions.

---

## 7. Security Observations Framework

Every time Dispatch identifies a workaround for a security control, it is logged in `SECURITY_OBSERVATIONS.md` and reported to CyberDefence as a configuration observation — not as an exploit.

Format:
```
## OBS-001 — Carbon Black does not block PowerShell loaded via IEX pipeline
- Control: Carbon Black process execution policy
- Observed: .txt files loaded via Get-Content | IEX execute without CB alert
- Risk: Arbitrary PS code execution bypasses CB script-based detection
- Recommendation: CB policy should monitor IEX pipeline, not only .ps1 process launch
- Reported to CyberDefence: [ ] pending
- Date: 2026-03-26
```

---

## 8. Development Principles

Derived from `IA_Mindsets_Principes_Indispensables.txt` — four principles selected for this project context:

**#2 MWE First** — One script, one machine, one app before any dashboard or reporting layer. Validate the deployment works before building the UI around it.

**#3 One Fact Per Step** — Validate IEX executes → then validate HTTPListener loads → then validate SSH tunnel → then validate xcopy. No compounding of unverified assumptions.

**#17 Validate Before Automate** — Test the deployment manually and confirm success before writing the automation script. A script validating an unknown state validates nothing.

**#18 Debt Visibility** — Every CB/GPO workaround gets an OBS-NNN reference in the code at the point of use. No silent workarounds, no `# TODO` without an ID and resolution condition.

---

## 9. Glossary

| Term | Definition |
|---|---|
| Node | FST workstation running Dispatch (the operator machine) |
| Target | NRC-managed endpoint receiving the deployment |
| D-SIG | Deployment signal: score + label + trend per machine/app combination |
| baseline_cycles | Consecutive successful deployments — weight of the reliability signal |
| Prusik Principle | Multi-node convergence on same failure reveals policy change vs. individual incident |
| MSIX / msixbundle | Microsoft Store app package format |
| Staging | Copying MSIX files to the target's local disk before installation |
| IEX | `Invoke-Expression` — the PS pipeline execution model that bypasses CB script detection |
| CLM | Constrained Language Mode — PS restriction on managed endpoints |
| CB | Carbon Black — endpoint protection blocking unsigned scripts and processes |
| STALE | D-SIG signal whose TTL has expired — shown as UNKNOWN on the dashboard |

---

*Dispatch — FST Team, NRC-CNRC. Internal use only. May 2026.*
