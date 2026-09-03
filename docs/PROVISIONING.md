# Provisioning VM 107 (`dispatch-01`) — Scripts de provisionnement

Scripts PowerShell dans `scripts/lab-vm/` pour provisionner et dépanner la VM de
développement/test **dispatch** (Proxmox VMID 107, `132.246.109.233`, Windows 11,
compte SSH `opencode`). Ils se connectent **par clé SSH** depuis le poste FST.

## Prérequis

- Clé SSH locale vers la VM : `~/.ssh/opencode` (clé d'accès admin).
- SSH 7+/OpenSSH pour Windows (commande `ssh`/`scp` disponible).

## Inventaire des scripts

| Script | Rôle | Idempotent |
|---|---|---|
| `inspect.ps1` | État de la VM : OS, archi, user, node/npm/codex/dotnet/cargo/winget, présence clé OpenAI | Oui (lecture seule) |
| `install-bootstrap.ps1` | Installe Node.js LTS (winget) + Codex CLI (`@openai/codex` npm global) | Oui (skip si présent) |
| `deploy-key.ps1` | Ajoute une clé publique d'une instance dans `opencode_authorized_keys` (tâche SYSTEM élevée + restauration ACL) | Oui (skip si clé déjà présente) |
| `verify.ps1` | Vérifie l'installation Codex et l'état d'authentification (auth.json / OPENAI_API_KEY) | Oui (lecture seule) |

## Usage

Chaque script prend en paramètres `-Target` (défaut `132.246.109.233`), `-User`
(défaut `opencode`) et `-Key` (défaut `~/.ssh/opencode`). Les valeurs par défaut
suffisent pour le poste FST.

> **Note** : le paramètre s'appelle `-Target` (et non `-Host`) car `$Host` est une
> variable automatique réservée dans PowerShell — utiliser `-Host` provoquait une
> erreur « read-only or constant ».

```powershell
# 1. Inspecter la VM
powershell -File scripts\lab-vm\inspect.ps1

# 2. Installer Node.js + Codex
powershell -File scripts\lab-vm\install-bootstrap.ps1

# 3. Ajouter l'accès d'un autre hôte (ex. une nouvelle instance)
powershell -File scripts\lab-vm\deploy-key.ps1 -PubKey "\\hote\path\to\id_ed25519.pub"

# 4. Vérifier Codex + statut d'authentification
powershell -File scripts\lab-vm\verify.ps1
```

### deplorer une clé (détail)

`deploy-key.ps1` prend la **clé publique** d'un hôte émetteur et l'ajoute au fichier
`C:\ProgramData\ssh\opencode_authorized_keys` de la VM. Le fichier est **verrouillé**
(`SYSTEM:(R)` + `Administrators:(R)`), donc la modification s'effectue via une **tâche
planifiée exécutée en `SYSTEM`** (`/RL HIGHEST`), qui accorde temporairement
`SYSTEM:(M)`, écrit la clé, puis **restaure** le verrou en lecture seule. Idempotent :
la présence de la clé est détectée sur le **corps b64 de la clé** (indépendant du
commentaire/tag) — si déjà présente, aucune modification.

**Détection robuste** : l'idempotence compare le corps de la clé (`AAAA...b64`), pas le
tag/commentaire `opencode@...` qui peut contenir des caractères mal normalisés si on le
cherche en regex.

## Vérification / test de bon fonctionnement

Après un provisionnement, confirmer que tout tourne :

```powershell
# État global (attend: OS Windows 11, HOST=..., NODE, NPM, CODEX présents)
powershell -File scripts\lab-vm\inspect.ps1

# Codex opérationnel + prêt à l'emploi (STATUT=AUTHETE) ou en attente de clé
powershell -File scripts\lab-vm\verify.ps1
```

**Test de connexion réel** depuis un hôte pourvu d'une clé :
```powershell
ssh -i <cle-de-l-hote> opencode@132.246.109.233 "whoami"   # → nrc0\opencode
```

**Re-run (idempotence)** : relancer `install-bootstrap.ps1` et `deploy-key.ps1` —
ils doivent se terminer sans erreur et sans duplication (`deja present`).

## Connexion & dépannage

Voir la page **Accès & connexion SSH** du corpus Dispatch (KBM+ / kbm-shared) et la doc
partagée `opencode-setup-documentation.md` pour : clés déployées par instance, tunnel
RDP, dépannage port 22 / firewall lié au binaire OpenSSH.