# Dispatch — Journal de progression

## 2026-05-05 — Session 1 : Infrastructure Proxmox

### État de départ
- VM 103 existante (`dispatch-win11`) — OVMF, 4c/8G/60G — détruite et remplacée

### Réalisé
- SSH config : alias `proxmox-dispatch` ajouté dans `~/.ssh/config` (clé `id_ed25519_netpulse`)
- **VM 103** `dispatch-win11-bios` créée — SeaBIOS/MBR, 4c/8G/60G, boot sata0 direct
  → Cible : réception image Ghost (MBR legacy)
- **VM 104** `dispatch-win11-uefi` créée — OVMF/GPT, 4c/8G/60G, ISO Win11-23h2 montée
  → Cible : installation fraîche UEFI si Ghost incompatible

### Résultat (2026-05-05)
- **VM 104** `dispatch-win11-uefi` confirmée fonctionnelle ✓
- VM 103 (SeaBIOS/MBR) écartée — incompatible Ghost
- VM 104 (OVMF/GPT) = cible de travail pour la suite

### Prochaine étape
1. Utiliser VM 104 comme base Ghost UEFI
2. Configurer image Win11 23h2 sur VM 104
3. Valider pipeline IEX / HTTPListener depuis cette VM

### Contexte technique
- Proxmox : alias canonique `proxmox-dispatch` (root, clé netpulse)
- VMs intouchables : 100, 101, 102
- ISO disponible : `Windows11-23h2-2024-12-file1.iso`
- Thin pool LVM à ~60% — warnings normaux, surveiller si nouveaux disques
- Modèle d'exécution CB-safe : scripts PS en .txt, IEX uniquement

## 2026-09-04 - Staging option B et preparation baseline 1

### Realise

- Ajout de `scripts/endpoint-setup/sync-packages.txt`, CB-safe et DryRun par defaut.
- Validation du catalogue partage et des SHA-256 avant copie, puis apres copie locale.
- Staging local de quatre fichiers dans `packages/`; second passage idempotent 4/4.
- Cisco Secure Client `5.1.2.42` relie au chemin local versionne dans `catalog.json`.
- Correction du serveur UI : `deploy.txt` resout maintenant le chemin MSI du catalogue.
- Ajout de `scripts/lab-vm/run-capability-baseline-remote.txt` pour executer uniquement
  le probe existant, avec hostname canonique et DryRun par defaut.

### Baseline 1

- Cibles identifiees : `NRC023496` et `NRC023437`.
- ICMP, SMB 445 et RPC 135 joignables.
- `C$` accessible apres authentification temporaire via Windows Credential Manager.
- Hostnames non resolus hors domaine; connexion transitoire par donnees d'execution.
- PsExec64 fourni par le relais, SHA-256 et signature Microsoft revalides localement.
- Probe execute sous SYSTEM sur les deux cibles; JSON bruts rapatries et valides.
- IEX et HTTPListener fonctionnels, FullLanguage, winget absent du contexte SYSTEM.
- WinHTTP : proxy configure sur NRC023496, acces direct sur NRC023437.
- Aucun MSI ni installateur execute sur une cible.

### Prochaine etape

Confirmer le DisplayName et la DisplayVersion Uninstall produits par Entrust avant de
lever `staged-detection-pending`. Planifier ensuite un premier deploiement Cisco controle.

## 2026-09-04 - Premier pilote Cisco confirme

- Cible unique : `NRC023437`; Cisco Secure Client 5.1.2.42.
- Registre Uninstall : version 5.1.2.42 confirmee.
- Service reel : `csc_vpnagent`, Running, demarrage Auto.
- D-SIG : 95, `real_deployment=true`, methode `msiexec-direct`.
- Aucun profil VPN XML approuve n'etait inclus; connexion utilisateur non testee.
- Le code MSI historique est reste nul. Cause PowerShell 5.1 corrigee prospectivement
  avec `Start-Process -Wait -PassThru`; codes 0, 1641, 3010 et 1603 testes localement.
- Verification distante non tronquee via JSON cible puis `Copy-Item` local.
- Decision humaine : installation acceptee comme reussie et processus Win32 valide.
- Aucun deploiement sur `NRC023496`; attendre une nouvelle instruction explicite.

## 2026-09-07 - Sprint 1 methodologique

- Baselines refondues sur les axes independants operateur/cible; biais de
  preparation manuelle des deux cibles historiques rendu explicite.
- Joignabilite operateur GitLabC DNS et TCP/443 observee depuis dispatch-01;
  autorisation Git repository toujours inconnue, aucune ecriture tentee.
- Catalogue migre au schema type version 2. Winget retire de la politique active;
  MSI Cisco/Entrust inchanges et chemin EXE valide en DryRun uniquement.
- DryRuns locaux Cisco, Entrust et Teams PASS; harnais UI et capture des codes de
  sortie PASS. Aucun acces cible ni installateur reel execute.
- Push direct `origin` neutralise dans la configuration locale. Revocation ou mise
  en lecture seule de la cle GitHub reste une action externe.
