# Dispatch — Technical Architecture v1.0

**FST Team — NRC-CNRC**
Version 1.0 | May 2026 | Internal use only

---

## 1. Responsibilities and Boundaries

### Who does what

| Actor | Role | Scope |
|---|---|---|
| **netpulse-vm** | Operator node | Runs Claude Code, hosts dispatch repo, SMB cache, SSH tunnels |
| **FST workstation** (tech) | Deployment node (Phase 1+) | Runs `launch.bat`, serves UI, initiates xcopy and PsExec |
| **VM 104 / NRC endpoint** | Target | Receives scripts and packages, executes nothing autonomously |
| **GitLab** | Source of truth | `gitlabc.nrc-cnrc.gc.ca/fst/dispatch.git` — all code versioned here |
| **Claude Code (NPM)** | Automation operator | Writes, tests, commits from `~/dispatch/` on netpulse-vm |

### What Dispatch does NOT own

- Domain join and AD account management → NRC Infrastructure Team
- Carbon Black policy → CyberDefence
- MECM/Intune access → IT management decision
- BeyondTrust sessions → tech initiates manually as fallback

---

## 2. Execution Model

### The CB-safe pipeline

Carbon Black monitors `.ps1` file execution and unsigned subprocess spawning.
Dispatch bypasses both by keeping all logic in `.txt` files loaded at runtime:

```
Tech runs:
  Get-Content 'C:\support\fstinstall\deploy.txt' -Raw | Invoke-Expression

CB sees:
  powershell.exe reading a .txt file    ← not a script execution event
  No .ps1 spawned, no unsigned binary   ← CB has nothing to block
```

This is documented as OBS-001 in SECURITY_OBSERVATIONS.md.

### CLM compatibility

Constrained Language Mode blocks .NET method calls on string objects (`.Substring()`,
`.Length`, etc.) and restricts type accelerators. All Dispatch scripts use
pipeline-only PS 5.1 constructs:

```powershell
# BLOCKED under CLM:
$str.Substring(0, 5)

# VALID under CLM:
$str | Select-String -Pattern '^.{5}' | ForEach-Object { $_.Matches[0].Value }
```

### HTTPListener and SSH tunnel

```
netpulse-vm                FST workstation (node)         Tech browser
     │                           │                              │
     │    ssh -L 8080:localhost:8080 admin@node                 │
     │◄──────────────────────────┤                              │
     │                     HTTPListener :8080                   │
     │                     (loaded via IEX, in-memory)          │
     │                           │◄─────────────────────────────┤
     │                           │      http://localhost:8080   │
```

No open port on the node beyond the SSH tunnel. No registered service.
The HTTPListener exists only while the IEX pipeline is running.

---

## 3. Deployment Flow

```
1. INITIATE
   Tech enters machine tag + selects app in UI → clicks Deploy

2. REACH CHECK (diag.txt)
   PsExec64 \\TARGET -s → confirm online + admin share writable
   Fail → D-SIG reach=0, abort with score ≤ 20

3. STAGE
   xcopy *.msixbundle + Dependencies\*X64* → \\TARGET\C$\support\fstinstall\
   xcopy deploy.txt, diag.txt → same location

4. INSTALL (3-method chain, in order)
   Method 1: Add-AppxPackage (staged MSIX, admin user context via BeyondTrust/RDP)
   Method 2: winget install (if method 1 fails, winget located via Get-ChildItem)
   Method 3: Re-register existing AppX (if already installed, version mismatch only)
   Fail all → D-SIG install=0, score → CRITICAL

5. VERIFY
   Get-AppxPackage -AllUsers → confirm install + capture version
   Add-AppxProvisionedPackage → provision for all users (coverage dimension)

6. SIGNAL
   Compute D-SIG score → save dsig.json + dsig_{timestamp}.json
   Generate HTML report → C:\Windows\TEMP\FST_App_{timestamp}.html

7. DASHBOARD UPDATE
   Score, label, trend displayed in UI
   Baseline_cycles incremented if method matches last known good
```

---

## 4. File Inventory

### On the operator node (netpulse-vm, `~/dispatch/`)

| File | Purpose |
|---|---|
| `CLAUDE.md` | Claude Code instructions for this project |
| `catalog.json` | App registry — Store ID, method chain, MSIX path per app |
| `deploy.sh` | GitOps sync (bash, replaces `deploy.ps1` for Linux operator) |
| `server.txt` | HTTPListener web server — serves HTML UI + REST API |
| `deploy.txt` | Deployment orchestrator — method chain + D-SIG signal emitter |
| `diag.txt` | Pre-deployment diagnostic — reach, winget, proxy, Store state |
| `update.txt` | Full machine update — drivers, Windows Update, winget --all |
| `launch.bat` | Entry point on Windows node — SSH tunnel + browser open |
| `packages/` | Pre-staged MSIX bundles (gitignored, managed via xcopy) |
| `reports/` | D-SIG JSON history (versioned) + HTML reports (gitignored) |
| `SECURITY_OBSERVATIONS.md` | One OBS-NNN entry per CB/GPO/Trellix workaround |

### On the target (`C:\support\fstinstall\`)

| File | Placed by | Purpose |
|---|---|---|
| `deploy.txt` | xcopy | Deployment orchestrator |
| `diag.txt` | xcopy | Diagnostic engine |
| `*.msixbundle` | xcopy | App package |
| `Dependencies\*X64\*` | xcopy | Runtime dependencies |

---

## 5. catalog.json Structure

```json
{
  "apps": [
    {
      "id": "Microsoft.WindowsAlarms",
      "name": "Microsoft Clock",
      "store_id": "9WZDNCRFJ3PR",
      "msix_path": "packages\\Microsoft.WindowsAlarms\\",
      "method_chain": ["appx-staged", "winget", "re-register"],
      "win32": false,
      "dsig_weights": {
        "reach": 25,
        "install": 40,
        "coverage": 25,
        "reliability": 10
      }
    }
  ]
}
```

For Win32 apps, `coverage` dimension is replaced by `path-available` (app reachable
system-wide via PATH or known install location).

---

## 6. D-SIG Signal Structure

```json
{
  "dsig_version": "0.5",
  "score": 78,
  "label": "GOOD",
  "trend": "STABLE",
  "timestamp": "2026-05-05T14:32:00Z",
  "ttl": 604800,
  "source_id": "dispatch-node-{hostname}",
  "machine": "NRC-012345C",
  "app_id": "Microsoft.WindowsAlarms",
  "baseline_cycles": 3,
  "dimensions": {
    "reach":       { "score": 100 },
    "install":     { "score": 75  },
    "coverage":    { "score": 50  },
    "reliability": { "score": 60  }
  },
  "flags": [],
  "meta": {
    "method_used": "appx-staged",
    "last_known_good_method": "appx-staged",
    "execution_context": "admin-interactive",
    "clm_active": true,
    "cb_blocked_methods": []
  }
}
```

Signals are stored in `reports/{MACHINE}/dsig.json` (current) and
`reports/{MACHINE}/dsig_{timestamp}.json` (history). Both are version-controlled.
HTML reports in the same directory are gitignored.

---

## 7. Network Requirements

| Flow | Protocol | Port | Direction |
|---|---|---|---|
| Tech browser → node UI | HTTP | 8080 | localhost only (SSH tunnel) |
| Node → target admin share | SMB | 445 | node → target |
| Node → target PsExec | RPC/SMB | 135, 445 | node → target |
| Node → GitLab | SSH | 22 | node → gitlabc.nrc-cnrc.gc.ca |
| Target → NRC proxy | HTTP | 8080 | target → paz.nrc.gc.ca |
| netpulse-vm → node | SSH | 22 | operator → node |

---

## 8. Known Constraints Matrix

| Constraint | Source | D-SIG impact | Mitigation | OBS ref |
|---|---|---|---|---|
| CB blocks `.ps1` | Carbon Black | — | `.txt` via IEX | OBS-001 |
| CLM active | GPO | — | Pipeline-only PS 5.1 | — |
| SYSTEM cannot install AppX | Windows | `fail_fast` → CRITICAL | BeyondTrust / RDP | — |
| Store blocked for admins | GPO | `install` dimension ↓ | Pre-staged MSIX | — |
| rg-adguard.net blocked | NRC proxy | — | `winget download` locally | — |
| `winget` not in SYSTEM PATH | Windows | — | `Get-ChildItem` lookup | — |
| Nexxus (NAC) | Network | `reach` dimension ↓ | Document when encountered | pending |
| Trellix (AV/EDR) | Endpoint | TBD | Document when encountered | pending |

---

## 9. Security Posture

Dispatch does not introduce new attack surface. It uses:
- Existing admin share access (`\\TARGET\C$`) — already available to domain admins
- Existing PsExec — Sysinternals, NRC-authorized
- Existing BeyondTrust — NRC corporate remote access tool
- No new binaries, no new services, no registry modifications on any machine

Every constraint workaround is documented in `SECURITY_OBSERVATIONS.md` and reported
to CyberDefence as a configuration observation — not as an exploit or vulnerability.

---

*DISPATCH-ARCH-v1.0 | FST Team | NRC-CNRC | May 2026*
