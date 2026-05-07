# KB-DISPATCH-001 — Windows 11 VM Creation on Proxmox

**Project:** Dispatch | **Author:** FST Team | **Date:** 2026-05-05
**Status:** Validated ✓ | **Applies to:** Proxmox VE 8.x, Win11 23H2, local-lvm thin pool

---

## Context

This KB documents the procedure for creating a Windows 11 target VM on the FST Proxmox host,
including all errors encountered during the initial setup and their fixes.
This VM serves as the Phase 0 Dispatch target (domain: ds.nrc.ca, Legacy network).

**Host:** `132.246.106.252` (root access, key `id_ed25519_netpulse`)
**Reserved VMs (do not touch):** 100, 101, 102

---

## Prerequisites

- Proxmox VE 8.x with `local-lvm` thin pool available
- Windows 11 ISO uploaded to `local` storage: `Windows11-23h2-2024-12-file1.iso`
- SSH access to Proxmox host from netpulse-vm
- Sufficient thin pool space (check: `pvesm status`)

Verify before starting:
```bash
pvesm status
pvesm list local | grep iso
```

Expected output:
```
local-lvm   lvmthin   active   ~148G total, ~113G available
local:iso/Windows11-23h2-2024-12-file1.iso   iso   iso   758458368
```

---

## Validated Procedure

### Step 1 — Create the VM

Use size-based allocation (`local-lvm:60`) — Proxmox names the LV automatically.
Do NOT pre-allocate with `pvesm alloc` (causes name collision errors).

```bash
VMID=104

qm create "$VMID" \
  --name "dispatch-win11-uefi" \
  --memory 8192 --cores 4 --cpu host \
  --numa 1 --balloon 0 --tablet 0 --onboot 0 \
  --scsihw virtio-scsi-pci \
  --sata0 local-lvm:60 \
  --net0 e1000e,bridge=vmbr0,firewall=0 \
  --boot order="ide2;sata0" \
  --bios ovmf \
  --efidisk0 local-lvm:1,format=raw,efitype=4m,pre-enrolled-keys=0 \
  --ide2 local:iso/Windows11-23h2-2024-12-file1.iso,media=cdrom \
  --vga std \
  --ostype win11 \
  --description "Dispatch Win11 | Phase 0 | OVMF/GPT | Legacy ds.nrc.ca"

qm config "$VMID"
```

### Step 2 — Verify configuration

```bash
qm config 104
```

Expected output (all fields must be present):
```
balloon: 0
boot: order=ide2;sata0
cores: 4
cpu: host
efidisk0: local-lvm:vm-104-disk-1,efitype=4m,pre-enrolled-keys=0,size=4M
ide2: local:iso/Windows11-23h2-2024-12-file1.iso,media=cdrom,size=740682K
memory: 8192
name: dispatch-win11-uefi
net0: e1000e=BC:24:11:xx:xx:xx,bridge=vmbr0
numa: 1
onboot: 0
sata0: local-lvm:vm-104-disk-0,cache=writeback,size=60G
scsihw: virtio-scsi-pci
vga: std
```

### Step 3 — Install Windows 11

```bash
qm start 104
```

Open Proxmox web console (noVNC). **Press any key immediately** when "Press any key to boot
from CD/DVD" appears — the prompt lasts ~3 seconds.

Complete the Windows 11 OOBE:
- Language: French (Canada) or English depending on target environment
- Skip Microsoft account — use local account during setup (domain join done post-install)
- Disable all telemetry options

### Step 4 — Post-install cleanup

After Windows installation completes, remove the ISO and take a baseline snapshot:

```bash
# Remove ISO from drive
qm set 104 --ide2 none,media=cdrom

# Set boot to disk only
qm set 104 --boot order=sata0

# Take baseline snapshot (before domain join)
qm snapshot 104 baseline-fresh-install --description "Win11 23H2 clean install, pre-domain"
```

### Step 5 — Backup and template (optional but recommended)

```bash
# Full backup to local storage
vzdump 104 --storage local --mode stop --compress zstd

# Create template for rapid redeployment
qm template 104
# Clone from template when needed:
# qm clone 104 <NEWVMID> --name dispatch-win11-clone --full
```

---

## Errors Encountered and Fixes

### ERR-001 — `pvesm alloc` syntax error

**Command attempted:**
```bash
pvesm alloc local-lvm vm-103-disk-0 4M
```

**Error:**
```
400 not enough arguments
pvesm alloc <storage> <vmid> <filename> <size> [OPTIONS]
```

**Root cause:** `pvesm alloc` requires a numeric VMID as second argument and a filename —
it is not designed for manual pre-allocation in this workflow.

**Fix:** Let `qm create` allocate disks automatically using size syntax (`local-lvm:60`).
Proxmox names the LV automatically as `vm-{VMID}-disk-{N}`.

---

### ERR-002 — efidisk clone failure (size mismatch)

**Error:**
```
TASK ERROR: clone failed: block job (mirror) error: drive-efidisk0:
Source and target image have different sizes
```

**Root cause:** Thin-provisioned EFI disks (4M) cannot be cloned via `qm clone` in
certain Proxmox versions due to a size rounding bug in the mirror job.

**Fix:** Do not clone VMs with efidisks via `qm clone`. Either:
- Create a fresh VM using the validated `qm create` command above
- Use `vzdump` + restore for full VM duplication

---

### ERR-003 — `scsi0: command not found` after `qm create`

**Error:**
```
scsi0: successfully created disk 'local-lvm:vm-103-disk-0,size=60G'
-bash: scsi0: command not found
```

**Root cause:** Bash interpreted `scsi0: ...` as a shell command (label syntax).
This occurs when `qm create` output is not properly captured and bash sees the
`scsi0:` prefix as a label followed by a command.

**Fix:** This is a display artifact only — the disk was created correctly.
Verify with `qm config <VMID>` immediately after creation.

---

### ERR-004 — "Invalid partition table" on boot (MBR/UEFI mismatch)

**Symptom:** VM boots to black screen with `Invalid partition table` message.

**Root cause:** Ghost image applied from a physical MBR-partitioned NRC machine
to a VM configured with OVMF (UEFI). UEFI firmware cannot boot MBR partition tables.

**Options:**
- **Option A (SeaBIOS):** Reconfigure VM to SeaBIOS for compatibility with MBR Ghost images.
  Loses UEFI/TPM 2.0 compliance for Win11.
- **Option B (clean install):** Install Win11 from ISO on OVMF VM. GPT partition table,
  fully UEFI-compliant, TPM 2.0 satisfied. **This is the validated path (VM 104).**

**Fix applied:** VM 103 (SeaBIOS/MBR) scrapped. VM 104 created with OVMF, clean Win11
install from ISO. VM 104 confirmed functional ✓.

---

### ERR-005 — Orphan disk `unused0` after cleanup

**Symptom:** After deleting `virtio0`, disk appears as `unused0` in `qm config`.

**Root cause:** Proxmox detaches disks to `unusedN` instead of deleting them
when `--delete` is used on a running or previously-run VM.

**Fix:**
```bash
qm set <VMID> --delete unused0
# If LV still exists:
lvremove -f pve/vm-<VMID>-disk-<N>
```

---

### ERR-006 — `deploy.sh` shebang failure on NixOS

**Error:**
```
-bash: ./deploy.sh: /bin/bash: bad interpreter: No such file or directory
```

**Root cause:** NixOS does not have bash at `/bin/bash`. Shebangs pointing to
`/bin/bash` fail. `/usr/bin/env bash` would work, but `bash deploy.sh` is simpler.

**Fix:** Always invoke as `bash deploy.sh`, never as `./deploy.sh` on NixOS/netpulse-vm.

---

### ERR-007 — Git push fails: `src refspec main does not match any`

**Error:**
```
error: src refspec main does not match any
error: failed to push some refs to 'gitlabc.nrc-cnrc.gc.ca:fst/dispatch.git'
```

**Root cause:** `git init` created branch `master` (default), but `deploy.sh`
and GitLab expect `main`.

**Fix:**
```bash
git branch -m master main
git push -u origin main
```

---

## Reference Configuration (VM 104 — Validated)

```
name: dispatch-win11-uefi
bios: ovmf
cores: 4 / memory: 8192 MB
sata0: local-lvm, 60G, cache=writeback
efidisk0: local-lvm, 4M, efitype=4m
net0: e1000e, bridge=vmbr0
vga: std
ostype: win11
domain: ds.nrc.ca (Legacy)
snapshot: baseline-fresh-install
template: VM 105 (clone available)
```

---

*KB-DISPATCH-001 | FST Team | NRC-CNRC | 2026-05-05*
