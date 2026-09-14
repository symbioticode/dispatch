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

---

## 2026-09-11 -- Session N : DISP-WINGET-001 -- C2 NRC052228 et decision O1.3

### Realise
- C1 (DryRun) valide sur dispatch-02 (9/9 fonctions, parse PASS).
- Paquet sprint3 applique sur GitLab (commit `7f72c92`, base `83d235d`),
  puis bundle `dispatch-main-7f72c92.bundle` livre a Codex, miroir GitHub
  synchronise exactement (HEAD `7f72c92`, arbre `26f7f11f`, fast-forward).
- C2 reel sur **NRC052228** via `run-winget-method-remote.txt` (staging +
  PsExec SYSTEM) : winget absent avant, **Method0 (assured script) reussie**,
  winget fonctionnel `v1.29.290` apres, PsExec exit 0, JSON distant/local
  SHA-256 identiques.
- **NRC022762** : aucun test d'execution (aucune mutation) -- canal SMB admin
  refusee (IPC$/C$ `Access is denied`, compte `frontline` sous IP), TCP/445 OK.

### Deviances actees (validees Andrei)
- NRC052228 etait jointe a `ds.nrc.ca` lors de l'execution C2 : resultat
  classe `srn-conforme-post-domain-join`, capture pre-jonction NON reproductible
  (revoir O8 comme mission separee). Ordre C2 adapte (NRC052228 en premier) a la
  demande explicite d'Andrei.
- Decision **O1.3 : chemin winget CONSERVE** (evidence post-jonction acquise).
- Strategie operationnelle : preparation APRES jonction = chemin nominal
  (ds.nrc.ca / res.nrc.gc.ca) ; CORP = etape manuelle ; hors domaine =
  non valide/experimental. See `Dispatch-Plan-Prochains-Sprints.md` section 1.3.

### Livrables C2
- Rapport : `docs/_work/winget-method-remote/NRC052228/req-disp-winget-001-c2-NRC052228-REPONSE.txt` (SHA `F9CA5E52...`)
- JSON : `docs/_work/winget-method-remote/NRC052228/winget-method-20260911-174621-NRC052228.json` (SHA `EA02EE15...`)

### Prochaine etape
1. Validation par Andrei des livrables C2 (rapport + JSON + hashes).
2. Apres feu vert : commit documentation (plan 1.3, mission, JOURNAL),
   puis synchronisation GitLab/GitHub via le canal relais.
3. Publier KBM+ (reportee) avec nommage des articles Jour 1-4 / numerotation.
4. Ouvrir revision O8 (capture pre-jonction image SRN vierge) en mission separee.

---

## 2026-09-14 -- DISP-PREP-001 -- UI preparation et verification decouplee

### Realise
- Ajout de `fst-verify.txt` et `prep-catalog.json` a la racine, avec runners
  read-only et fstupdate sous `scripts/lab-vm`.
- C1 local sur NRC023499 : JSON valide, winget fonctionnel `v1.29.290`, aucune
  mutation.
- C2 read-only sur NRC052228 sous SYSTEM : JSON distant/local identique,
  winget fonctionnel `v1.29.290`, aucune mutation.
- `server.txt` v0.7.0 : routes `/prep/verify` et `/prep/run`, nouveaux types de
  job, polling des artefacts et section UI de preparation post-reimaging.
- C3 local : `/prep/verify` retourne 202 puis success; `/prep/run` refuse les
  postes operateur avant creation de job.

### Bugs trouves et corriges
- La sortie de `winget source list` polluait `Receive-Job` et transformait
  `winget.functional` en tableau. La sortie native est maintenant supprimee et
  un seul code entier est retourne.
- Les lignes de journal lues a distance conservaient leurs proprietes ETS de
  remoting; leur serialisation produisait un JSON invalide de taille excessive.
  Chaque ligne est maintenant convertie explicitement en chaine avant JSON.

### Limite de mission
- `run-fstupdate-remote.txt` a ete parse et cable uniquement. Il n'a jamais ete
  execute. Toute preparation reelle reste soumise a une mission et une
  confirmation de cible distinctes.

### UI v0.7.1 - retour d'execution longue
- Ajout d'un indicateur anime et d'un compteur de temps pour les jobs en cours.
- `prep-run` affiche explicitement une duree normale de 20 a 30 minutes et
  demande de patienter lorsque le runner ne produit pas encore de nouveau log.
- Ajout d'un bouton Reset qui efface le formulaire, le statut et les logs dans
  le navigateur sans interrompre le processus distant actif.
- `startedAt` est maintenant retourne par `/status/{jobId}` pour calculer la
  duree ecoulee cote navigateur.
- TODO D-SIG : conserver cette mesure comme future dimension de fiabilite et
  de diagnostic. Le signal structure devra utiliser les timestamps serveur et
  distinguer duree totale, execution distante et finalisation/rapatriement;
  le compteur visuel du navigateur n'est pas une preuve suffisante a lui seul.
