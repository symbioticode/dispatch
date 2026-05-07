# Dispatch -- Journal de progression

## 2026-05-05 -- Session 1 : Infrastructure Proxmox

### Etat de depart
- VM 103 existante (`dispatch-win11`) -- OVMF, 4c/8G/60G -- detruite et remplacee

### Realise
- SSH config : alias `proxmox-dispatch` ajoute dans `~/.ssh/config` (cle `id_ed25519_netpulse`)
- **VM 103** `dispatch-win11-bios` creee -- SeaBIOS/MBR, 4c/8G/60G, boot sata0 direct
  -> Cible : reception image Ghost (MBR legacy)
- **VM 104** `dispatch-win11-uefi` creee -- OVMF/GPT, 4c/8G/60G, ISO Win11-23h2 montee
  -> Cible : installation fraiche UEFI si Ghost incompatible

### Resultat
- **VM 104** `dispatch-win11-uefi` confirmee fonctionnelle
- VM 103 (SeaBIOS/MBR) ecartee -- incompatible Ghost
- VM 104 (OVMF/GPT) = cible de travail pour la suite

### Contexte technique
- Proxmox : `132.246.106.252` (root, cle netpulse)
- VMs intouchables : 100, 101, 102
- ISO disponible : `Windows11-23h2-2024-12-file1.iso`
- Thin pool LVM a ~60% -- warnings normaux, surveiller si nouveaux disques
- Modele d'execution CB-safe : scripts PS en .txt, IEX uniquement

---

## 2026-05-07 -- Session 2 : WSL, OpenFOAM, Structure depot

### Etat de depart
- VM 104 fonctionnelle
- WSL installe pour l'admin uniquement
- Scripts a la racine, pas de structure de depot

### Realise

#### WSL
- **DISP-WSL-001 diagnostique** : `ERROR_ALREADY_EXISTS` cause par une cle
  orpheline dans `HKCU:\...\Lxss` avec `State=4` (installation bloquee).
  Nom de distribution invalide sur certains builds Win11 24H2.
- `wsl_ubuntu_install.txt` v2.0.1 produit et valide -- gere la remediation
  du registre, decouverte dynamique du nom de distribution, fallback
  `--web-download`.
- **DISP-WSL-002** identifie : `wsl --install` enregistre la distribution
  uniquement sous `HKCU` de l'admin. Les autres utilisateurs (ex. diasma)
  voient "no installed distributions".
- `wsl_ubuntu_install_allusers.txt` v1.0.0 produit -- export tarball vers
  `C:\WSL\`, tache planifiee `FST-WSL-RegisterUser` pour enregistrement
  automatique a chaque premier login utilisateur.
- **Correction SKILL appliquee** : `Join-Path` limite a 2 segments en
  positionnel sur PS 5.1. Forme correcte :
  `Join-Path (Join-Path "a" "b") "c"`. Reglee dans tous les scripts futurs.

# Projet Client - Dispatch Lead #1

#### OpenFOAM
- **Arbitrage OF8 vs OF12 sur Ubuntu 24.04** :
  - Methode apt (`openfoam8`) : morte sur 24.04 (`apt-key` deprecie).
  - Compilation source OF8 : faisable avec GCC 11 en parallele (GCC 13
    par defaut incompatible). Non trivial -- a tester sur machine 16 GB.
  - OF12 : supporte nativement Ubuntu 24.04, methode apt operationnelle.
- `openfoam12_install_apt.sh` v1.0.0 produit -- suit procedure officielle
  openfoam.org/download/12-ubuntu/ avec corrections 24.04 (cle GPG via
  `trusted.gpg.d`, detection conflit MPICH, nettoyage `.bashrc`).
- `openfoam8_install_source.txt` v1.0.0 produit -- GCC 11 force via
  `prefs.sh`, compilation depuis sources, `-j4` par defaut (WSL2-safe).
- **Plan valide** : OF12 deploye pour Maude (apt, rapide). OF8 teste en
  compilation sur machine 16 GB avant reproduction.

#### Structure depot et deploy
- Structure v2 definie et appliquee via `migrate_structure_v2.ps1` :
  ```
  dispatch\
  ├── deploy.ps1
  ├── .gitignore
  ├── docs\
  ├── scripts\
  │   ├── endpoint-setup\   (scripts PS .txt pour endpoints Windows)
  │   └── user-software\    (scripts Bash pour WSL/Linux)
  └── _work\                (gitignore)
  ```
- `deploy.ps1` v2.0.0 produit -- detection de noeud automatique (auteur
  vs VM), scopes mis a jour pour la nouvelle structure, mode VM pull-only.
- `.gitignore` cree -- `_work/`, logs, packages exclus ; D-SIG JSON inclus.
- **Probleme identifie** : depot non initialise (`fatal: not a git
  repository`). A resoudre avant premier `deploy.ps1`.

### Bugs documentes (SKILL powershell-windows-patterns)
| Bug | Cause | Regle |
|-----|-------|-------|
| `ParameterBindingException` sur `Join-Path` | 3 segments positionnels | Max 2 segments, nester les appels |
| `Unexpected token` sur em-dash `--` | Caractere non-ASCII en CP1252 | ASCII only dans tous les scripts PS |
| Erreur parse sur here-string JSON | `:` interprete en CLM | JSON via tableau de strings, jamais here-string |

### Prochaine etape
1. Initialiser le depot Git et connecter GitLabC :
   ```powershell
   cd C:\Users\admin.andre.dingarea\dispatch
   git init
   git remote add origin git@gitlabc.nrc-cnrc.gc.ca:fst/dispatch.git
   git add --all
   .\deploy.ps1 -Message "init: depot DISPATCH structure v2"
   ```
2. Configurer la VM Win11 : cloner le depot, valider `deploy.ps1 -Pull`.
3. Tester compilation OF8 sur machine 16 GB.
4. Deployer OF12 pour Maude via `openfoam12_install_apt.sh`.
5. Reprendre DISP-WSL-002 : valider tache planifiee sur machine cliente.
