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
- Proxmox : `132.246.106.252` (root, clé netpulse)
- VMs intouchables : 100, 101, 102
- ISO disponible : `Windows11-23h2-2024-12-file1.iso`
- Thin pool LVM à ~60% — warnings normaux, surveiller si nouveaux disques
- Modèle d'exécution CB-safe : scripts PS en .txt, IEX uniquement
