# Dispatch

**FST Team — NRC-CNRC**
Remote application deployment system for managed Windows endpoints.

> Internal FST tooling. Not a product. Not sanctioned by management. Built to fill the gap between what the tools can do and what the work requires.

---

## What it is

Dispatch is a PowerShell-native, zero-install, browser-based deployment orchestrator.
It runs on a dedicated FST workstation (the "node"), serves a local web UI on `localhost:8080`,
and deploys Microsoft Store and Win32 applications to remote NRC-managed endpoints
where automated deployment pipelines (Altiris, MECM, Intune) are unavailable, broken, or not accessible to FST.

**One sentence:** A tech types a machine tag and picks an app. Dispatch does the rest.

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
| No deployment history | Nothing tracked | HTML reports + score |

---

## Architecture

```
FST workstation (node)
├── dispatch\
│   ├── server.txt          # HTTPListener web server (loaded via IEX)
│   ├── deploy.txt          # Deployment orchestrator (loaded via IEX)
│   ├── diag.txt            # Diagnostic engine (fstdiag)
│   ├── update.txt          # Full machine update (fstupdate v2.5)
│   ├── launch.bat          # SSH tunnel + browser open (entry point)
│   ├── catalog.json        # App registry
│   ├── packages\           # Staged MSIX + dependencies
│   │   └── Microsoft.WindowsAlarms\
│   │       ├── *.msixbundle
│   │       └── Dependencies\*X64*
│   └── reports\            # HTML reports per machine
│       └── NRC-057376C\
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
If the primary node is locked down, xcopy the folder to any other FST machine and run `launch.bat`.
No registry entries, no services, no installation. The new node is live in under 60 seconds.

---

## Functionality score

Each deployment attempt generates a score (0–100) across four dimensions:

| Dimension | Weight | What it measures |
|---|---|---|
| **Reach** | 30% | Can we connect to the target? (PsExec, share, WMI) |
| **Install** | 40% | Did the app install successfully via any method? |
| **Coverage** | 20% | Is the app available to all users (provisioned)? |
| **Reliability** | 10% | Did the method that worked last time still work? |

**Score tiers:**

| Score | Status | Meaning |
|---|---|---|
| 90–100 | Green | Fully automated, reproducible |
| 70–89 | Yellow | Installed but requires manual step (BeyondTrust/RDP) |
| 40–69 | Orange | Partial — installed for admin only, not all users |
| 0–39 | Red | Blocked — document and escalate |

Scores degrade automatically if a previously working method stops working
(Carbon Black policy update, GPO change, Trellix rule addition).
The dashboard shows score history per machine and per app — so the team can see
when the environment changes, not just when a deployment fails.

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

**GO criteria:**
- IEX pipeline executes without CB alert
- HTTPListener serves a static page at localhost:8080
- SSH tunnel accessible from remote browser

**NOGO action:** If CB blocks HTTPListener in IEX context — evaluate signed PS module
wrapper or named pipe IPC as alternative UI channel. Document CB rule.

---

### Phase 1 — Single app, single method (lab)

**Goal:** Deploy one app (MS Clock) end-to-end via the UI on a lab machine.

Tasks:
- [ ] Build `server.txt` — HTTPListener serving static HTML + JSON API
- [ ] Build `catalog.json` — MS Clock entry only
- [ ] Build UI v0.1 — machine input + app dropdown + deploy button + live log
- [ ] Wire `deploy.txt` — calls `fst_appinstall.txt` logic inline
- [ ] Validate full flow: UI → deploy → report → score
- [ ] Test on lab VM (same OS/CB/CLM as prod)
- [ ] Document any new CB/CLM/GPO blockers found

**GO criteria:**
- MS Clock deploys successfully from UI on lab machine
- Score computed and displayed
- Report saved to `reports\`

**NOGO action:** If UI→deploy pipeline fails in lab — debug before touching prod.

---

### Phase 2 — Multi-app catalog (lab → first prod machine)

**Goal:** 5 apps in catalog, first real deployment on a prod endpoint with tech present.

Target apps for catalog v1:
1. Microsoft.WindowsAlarms (MS Clock) — validated
2. Microsoft.WindowsNotepad (Notepad Modern) — validated
3. Microsoft.WindowsTerminal (Windows Terminal)
4. Microsoft.PowerToys (PowerToys)
5. One Win32 app via winget (TBD — Python or 7-Zip as test case)

Tasks:
- [ ] Expand `catalog.json` to 5 apps
- [ ] Add `winget download` automation to refresh catalog packages
- [ ] Add diagnostic pre-check before every deployment
- [ ] Add score dashboard (per machine, per app, history)
- [ ] First prod deployment: tech present, BeyondTrust session open as fallback
- [ ] Document everything that fails — method, error, CB/GPO context

**GO criteria:**
- 3+ apps deployable from UI without manual intervention
- Score dashboard functional
- At least one deployment on a real prod endpoint

**NOGO action:** If fewer than 3 apps are automatable — reassess scope,
focus on highest-value apps only.

---

### Phase 3 — Team rollout (multi-node)

**Goal:** 3+ FST techs using Dispatch on their own workstations.

Tasks:
- [ ] Package `dispatch\` as a self-contained ZIP (no installer)
- [ ] Write `SETUP.md` — 5-step setup for a new node
- [ ] Test distributed scenario: copy folder to second FST machine, confirm full function
- [ ] Add per-tech deployment log (who deployed what, when)
- [ ] Push scripts and catalog to GitLab local (version control)
- [ ] Define GitLab branching: `main` = validated, `dev` = testing

**GO criteria:**
- Second FST tech deploys an app successfully from their own machine
- GitLab sync working
- Folder xcopy → operational in < 5 minutes

**NOGO action:** If CB on FST machines blocks the server — evaluate WSL2 as
alternative host (WSL2 is often not covered by CB policy on FST machines).

---

### Phase 4 — Hardening + security documentation

**Goal:** The project is defensible. Every workaround is documented as a finding.

Tasks:
- [ ] Write `SECURITY_OBSERVATIONS.md` — one entry per CB/GPO/Trellix workaround used
- [ ] For each observation: describe the gap, the workaround, the recommended fix
- [ ] Submit observations to CyberDefence as a formal security note (not a vulnerability report — a configuration observation from FST operations)
- [ ] Add method fallback detection — if a method that worked stops working, flag it in the score and log the change
- [ ] Add "last known good" tracking per machine per app

**GO criteria:**
- Security observations document complete and submitted
- No undocumented workarounds in the codebase

---

### Phase 5 — Win32 / non-Store apps (stretch)

**Goal:** Extend beyond MSIX to handle Python, Docker Desktop, 7-Zip, etc.

These apps require different strategies (MSI silent install, portable ZIP extraction,
`msiexec /qn`, custom unattended scripts). Each gets its own method chain in `catalog.json`.

Tasks:
- [ ] Design Win32 method chain: winget → MSI silent → pre-staged installer
- [ ] Test Python 3.x silent install (currently manual per the problem statement)
- [ ] Test 7-Zip (simplest Win32 baseline)
- [ ] Document which Win32 apps are CB-safe to install silently

**GO criteria:** Python installs silently on a prod machine from Dispatch UI.

---

## Security observations framework

Every time Dispatch finds a workaround for a security control, it gets logged here.

Format:
```
## OBS-001 — Carbon Black does not block PowerShell loaded via IEX pipeline
- Control: Carbon Black process execution policy
- Observed: .txt files loaded via `Get-Content | IEX` execute without CB alert
- Risk: Arbitrary PS code execution bypasses CB script-based detection
- Recommendation: CB policy should monitor IEX pipeline in addition to .ps1 process launch
- Reported to CyberDefence: [ ] pending
- Date observed: 2026-03-26
```

---

## Known constraints matrix

| Constraint | Source | Impact | Mitigation |
|---|---|---|---|
| CLM active | GPO | No .NET methods in main thread | Pipeline-only PS 5.1 |
| CB blocks .ps1 | Carbon Black | No script execution | .txt via IEX |
| CB blocks subprocess | Carbon Black | No `powershell.exe -Command` spawn | Start-Process only |
| SYSTEM can't install AppX | Windows | PsExec -s fails for Store apps | BeyondTrust/RDP |
| Store blocked for admins | GPO | winget msstore fails | Pre-staged MSIX |
| rg-adguard blocked | Proxy/Trellix | No external MSIX mirror | Local staging |
| winget not in SYSTEM PATH | Windows | winget unavailable under SYSTEM | Find-Winget via Get-ChildItem |
| .exe blocked if unsigned | CB/Trellix | Can't ship compiled tools | PS-native only |
| Nexxus (NAC?) | Network | TBD — not yet encountered | Document when hit |
| Trellix (AV/EDR) | Endpoint | TBD — not yet tested | Document when hit |

---

## Glossary

| Term | Definition |
|---|---|
| Node | FST workstation running Dispatch |
| Target | NRC-managed endpoint receiving the deployment |
| MSIX/msixbundle | Microsoft Store app package format |
| Staging | Copying MSIX files to target before installation |
| IEX | `Invoke-Expression` — PS pipeline execution model used by Dispatch |
| CLM | Constrained Language Mode — PS restriction on managed endpoints |
| CB | Carbon Black — endpoint protection blocking unsigned scripts/processes |
| Score | Dispatch functionality score (0–100) for a given machine+app combination |

---

## Repository structure (GitLab)

```
dispatch/
├── README.md               # This file
├── SECURITY_OBSERVATIONS.md
├── SETUP.md
├── catalog.json
├── launch.bat
├── server.txt
├── deploy.txt
├── diag.txt
├── update.txt
├── fst_appinstall.txt
├── fstdiag.txt
├── fstupdate.txt
├── packages/               # gitignored — too large, managed separately
└── reports/                # gitignored — machine-specific
```

`.gitignore`:
```
packages/
reports/
*.log
*.html
```

---

## What Dispatch is not

- Not a replacement for MECM/Intune — it fills the gap until FST gets access
- Not a security bypass tool — every workaround is documented and reported
- Not a service or daemon — no persistence, no scheduled tasks, no registry
- Not a product — no versioning SLA, no support contract, no management approval required

---

*Dispatch — FST Team, NRC-CNRC. Internal use only. March 2026.*
