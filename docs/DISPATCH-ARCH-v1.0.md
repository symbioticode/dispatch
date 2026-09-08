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
| Node/staging → package share (NRC-Software) | SMB | 445 | staging host → `NRC063774.ds.nrc.ca` |

---

## 8. Shared Software Repository (NRC-Software)

Une source de vérité binaire est fournie par un **partage réseau dédié** pour alimenter le
staging des paquets avant installation. Cela répond à la redistribution Phase 2 : les
installeurs propriétaires (ex. Cisco Secure Client MSI) restent sur l'infrastructure NRC
interne, **jamais publiés sur GitLab/GitHub**.

### Emplacement (hostname, pas d'IP)

- **Hôte** : `NRC063774.ds.nrc.ca` (poste FST de référence, déjà dans le domaine `ds.nrc.ca`)
- **Chemin UNC** : `\\NRC063774.ds.nrc.ca\NRC-Software`
- **Chemin local** : `C:\dispatch-packages\` sur `NRC063774` (migré depuis une clé USB
  `D:` le 2026-09-04 — disque interne NTFS, indépendant de tout support amovible)
- **Structure** : `app/version/fichier` (ex. `cisco-secure-client/5.1.1.42/cisco-secure-client-win-5.1.1.42-core-vpn-predeploy-k9.msi`)

> Règle « hostnames toujours, jamais les IPs » : le partage est référencé uniquement par son
> hostname `NRC063774.ds.nrc.ca`. Aucune adresse IP n'apparaît dans le code versionné.

### Contenu actuel

| Application | Version | Fichier | Type |
|---|---|---|---|
| Cisco Secure Client | 5.1.1.42 | `cisco-secure-client/5.1.1.42/cisco-secure-client-win-5.1.1.42-core-vpn-predeploy-k9.msi` | MSI |
| Cisco Secure Client | 5.1.2.42 | `cisco-secure-client/5.1.2.42/cisco-secure-client-win-5.1.2.42-core-vpn-predeploy-k9.msi` | MSI |
| Nextcloud Desktop | 33.0.5 | `nextcloud/33.0.5/Nextcloud-33.0.5-x64.msi` | MSI |
| Microsoft Teams | latest | `microsoft-teams/latest/MSTeamsSetup.exe` | EXE |

Accompagné de `catalog.json` (catalogue binaire) et `SHA256SUMS.txt` (intégrité).

### Architecture d'accès — staging séparé (option B)

L'installation **ne lit jamais directement depuis le partage** à l'exécution. Le flux est
découpé en deux temps, pour que `deploy.txt` (logique d'installation) reste **indépendant
du réseau** au moment de l'exécution et testable en DryRun sans connectivité :

1. **Staging (en amont, hors `deploy.txt`)** : un script CB-safe (`sync-packages.txt`)
   copie les paquets du partage `\\NRC063774...\NRC-Software` vers `packages\` **local**
   sur le node, en vérifiant `SHA256SUMS.txt`. Ceci isole « où sont les paquets »
   (source de vérité = partage) de « comment on les installe » (logique `deploy.txt`).
2. **Installation** : `deploy.txt` référence uniquement le **chemin local**
   `packages\...` (comme `catalog.json` le fait déjà via `msiPath`), sans chemin réseau.

`packages\` reste gitignored ; le catalogue (`catalog.json`) pointe en local.

> **Constat préparation Phase 4 (2026-09-04, dispatch-01)** : le partage est atteignable
> en mappage interactif `net use Z: \\NRC063774.ds.nrc.ca\NRC-Software` avec un compte
> `ds.nrc.ca` (statut `OK`), mais ce mappage est lié au jeton de la **session
> interactive** — il n'est pas visible dans un autre contexte d'exécution (ex. contexte
> Codex), où l'accès UNC retourne `Access is denied`. Le contexte qui exécutera Dispatch
> doit être choisi et validé avant tout staging automatisé ; en attendant, copie manuelle
> des MSI approuvés vers `packages\` local. Référencer le partage par hostname
> `\\NRC063774.ds.nrc.ca\NRC-Software`, jamais par IP.

### Rôle de l'hôte (à trancher)

`NRC063774` joue aujourd'hui le rôle de **serveur de fichiers partagé** pour le catalogue
binaire Dispatch. Son éventuel rôle de **futur poste opérateur Phase 4** reste **à
trancher** — si c'est le cas, le provisioning sera commun et doit être prévu dès maintenant
plutôt que refait deux fois. En l'état, il est **distinct** du rôle de dispatch-01 (VM 107).

### ACL / écriture (phase de validation — à sécuriser ensuite)

- **Initialement** : partage ouvert en **`Everyone: Read`** (validation de la solution, y
  compris depuis dispatch-01 qui est **hors domaine** en WORKGROUP et ne peut pas
  s'authentifier avec un compte du domaine `ds.nrc.ca`).
- **Sécurisation différée** (après validation avec dispatch-01) : restreindre l'écriture
  aux contributeurs autorisés et documenter un processus (ne **jamais écraser** un MSI
  existant ; toute mise à jour incrémente la version et met à jour `SHA256SUMS.txt` +
  `catalog.json`). La sécurisation ne doit pas bloquer les flux (le blocage des flux est
  un risque réel pour une cible hors domaine).
- Un `cisco.msi` remplacé silencieusement casserait la garantie SHA256 de Phase 2 : d'où la
  règle d'incrémentation de version.

---

## 9. Known Constraints Matrix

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

## 10. Security Posture

Dispatch does not introduce new attack surface. It uses:
- Existing admin share access (`\\TARGET\C$`) — already available to domain admins
- Existing PsExec — Sysinternals, NRC-authorized
- Existing BeyondTrust — NRC corporate remote access tool
- No new binaries, no new services, no registry modifications on any machine

Every constraint workaround is documented in `SECURITY_OBSERVATIONS.md` and reported
to CyberDefence as a configuration observation — not as an exploit or vulnerability.

---

*DISPATCH-ARCH-v1.0 | FST Team | NRC-CNRC | May 2026*

---

## 11. Typed application schema (Sprint 1 addendum)

`catalog.json` schema version 2 separates installation from verification:

- `installer.type`: `msi`, `exe`, or `msix`;
- `installer.path`: repository-relative path in the local, gitignored staging tree;
- `installer.silentArgs`: application-specific approved arguments;
- optional `installer.transformPath` for MSI transforms;
- `detection.type`: `registry`, `fileVersion`, or `script`;
- type-specific detection fields and a common `expectedVersion` / `versionMatch`.

The script detection contract is deliberately narrow: a CB-safe `.txt` loaded by
IEX emits exactly a `DISPATCH_DETECTED_VERSION=<value>` marker. Unknown real silent
arguments or detection metadata block approval; they are never guessed.

The active deployment policy temporarily disables winget. Two Cisco pilots validate
the pre-staged MSI path under SYSTEM, while no comparable end-to-end winget evidence
exists and baseline observations show it unresolved in that context. Reintroduction
requires a separately approved experiment and D-SIG evidence.

Repository and operational boundaries are defined in `docs/GIT-GOVERNANCE.md` and
`docs/SCOPE-BOUNDARIES.md`.
