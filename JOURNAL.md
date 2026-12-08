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
- Proxmox : `pve.lab.local` (root, cle netpulse)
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

---

## 2026-12-08 -- DISP-H25-001 / 002 / 003 / 004 -- Console DISPATCH-25H2 et premier pilotage Legacy

### Etat de depart
- Serveur DISPATCH historique (`server.txt`, port 8080) indisponible ; la question etait de savoir si la console 25H2 pouvait fonctionner sans lui, depuis une machine Legacy.
- Sous-dossier `_work\console-web\` contenant la mission et les scripts livres (simulation uniquement sous PS7/Linux).

### Realise (faits observes)
- Machine operatrice : `NRC063774`, domaine `ds.nrc.ca`, `PartOfDomain=True`, PowerShell 5.1.26100.9818, `FullLanguage`, session administrateur, identite `dsnrcca\admin.andre.dingarea`.
- Port **8081 deja occupe** par `macmnsvc.exe` (McAfee Agent) -> port d'essai **18092** retenu, libre ; `DISPATCH_H25_DOMAINS=DSNRCCA`.
- Console autonome : son propre `HttpListener` (`http://localhost:18092/`), sa file de jobs, son etat `_work\h25\state.json`, et des runners `powershell.exe ... Get-Content h25-run-remote.txt | IEX`. **Aucune dependance vers `server.txt` ni le port 8080.**
- Paquet verifie : ASCII, sans BOM, AST 0 erreur sur les 3 scripts, 0 IPv4 ; PsExec `C:\ApprovedTools\PsExec64.exe` signature `Valid`, signataire Microsoft Corporation.
- Installation dans `scripts\zone25h2\` + triage a la racine. Harnais local `scripts\lab-vm\test-h25-console.ps1` : 10/10 PASS apres correction de quatre attentes erronnees du harnais (corps 400 via `ErrorDetails`, 6 echecs simules volontaires, 1 hotte operateur sautee, portee des jobs).
- Cible unique `NRC-023015` (DSNRCCA) : DNS resolu, TCP/445 ouvert, `C$` accessible. Le nom sans tiret ne resolait pas ; le runner essayait les deux candidats et retenait le bon.
- **Status reussi** : `REBOOT_PENDING`, build 26100.6899, `24H2`, `freeGB=23.8`, `rebootPending=[PendingFileRenameOperations]`, marqueur recu, hash local == hash distant.
- **Check d'abord non ingere** : le triage s'executait et ecrivait son JSON sur la cible, mais le marqueur stdout ne revenait pas (`psexec_failed`, exit 0), reproductible deux fois. Correctif applique au runner : fallback lecture du `FST_TRIAGE_*.json` le plus recent via le partage admin, fenetre de 5 s. Apres correction : Check **ingere** (`state=done`, `verdict=NOT_READY`), hash local == hash distant `F57EFC1C...44D4A149`.
- **Media 25H2** : ISO du Bureau = 24H2 build 26100.1, images Home/Pro/Education sans Enterprise ; ISO 25H2 proposee = `CLIENT_CONSUMER en-us` 7,2 Go, hors plage ISO du catalogue (22000-26099). Retenu : **MSU KB5054156** (enablement package 24H2->25H2), 170 885 octets, signature Microsoft, SHA-256 `92EDDA7E...044C`. Staged dans `packages\win11-25h2\enablement-package.msu`, SHA renseigne dans la seule entree `win11-25h2-ekb`.
- **Dry-run 25H2 execute** sur `NRC-023015` avec l'EKB : `state=BLOCKED`, causes `free space 23.8 GB < 40 GB`, `reboot pending`, `staged media not found`. Aucune mutation (`dryRun=true`).
- Console laissee en service sur `http://localhost:18092/` (PID 18192, `simulate=false`).

### Incidents -- redemarrage du poste operateur (2026-12-08)
- Apres le dry-run (10:17:18 local), arret inattendu a 10:27:16 local (`EventLog 6008`), aucun `1074` : pas d'arret planifie.
- `Kernel-Power 41` a 11:06:16 (`BugcheckCode=159`) et `BugCheck 1001` : **0x0000009F DRIVER_POWER_STATE_FAILURE**, dump `C:\WINDOWS\Minidump\120826-18296-01.dmp`.
- Le poste est revenu sur `ds.nrc.ca` avec `PartOfDomain=True` ; la console a ete relancee et la cible `NRC-023015` est de nouveau joignable (DNS, TCP/445, `C$`).
- Le pilote fautif n'est pas identifie sans analyse du dump ; aucune correlation causale avec le dry-run n'est affirmee (celui-ci a termine 10 min plus tot, sans chemin de reboot).

### Suite apres retour sur Legacy (2026-12-08, apres 12:00 local)
- Console relancee et operationalle sur `http://localhost:18092/`.
- Consigne client : `NRC-058493` liberera 100 Go par l'utilisateur (aucune action de notre part) ; **lecture seule autorisee** sur `NRC-023015` et `NRC-023160`.
- Nettoyage de `NRC-023015` lance avant cette consigne, laisse terminer sur decision : `freeGBBefore=23.9`, `freeGBAfter=36.0`, `freedGB=12.1`, toutes les etapes `ok=true` (DO cache, WU cache, Windows\Temp > 7 j, DISM component cleanup, user-temp ignore, Windows.old non supprime). **Aucun reboot lance.** Preuve : `_work\console-web\cleanup-evidence-20261208T173629Z.log` et JSON cible SHA `BF46ACF3...95E25`.
- Nouveau defaut : le marqueur stdout est aussi perdu pour l'action `cleanup` ; le correctif ne couvrait que `triage`. Correctif generique a prevoir dans `h25-run-remote.txt` (mission distincte). Le resultat reel a ete lu via le partage admin, pas inventé.
- Controles **lecture seule** rejoues avec succes :
  - `NRC-023015` : Check `done`, `NOT_READY`, 36.0 GB, build 26100, reboot en attente ; Status `REBOOT_PENDING`.
  - `NRC-023160` : Check `done`, `ACTION_REQUIRED`, **build 22631 (23H2)**, 288.2 GB, reboot en attente ; Status `REBOOT_PENDING`. Ce build sort de la plage EKB (26100) : la voie ISO serait necessaire, non disponible.
- `NRC-058493` : aucune action, en attente de la notification client.

### DISP-H25-005 -- serveur OpenSSH pour le tunnel (2026-12-08)
- Mission ouverte puis executee : `docs\mission-DISP-H25-005-openssh-tunnel.md`.
- Avant : `sshd` `Stopped`/`Manual`, regle pare-feu `OpenSSH-Server-In-TCP` deja active, `C:\ProgramData\ssh\` sans config ni cle.
- Apres : `C:\ProgramData\ssh\sshd_config` ecrit (port 22, `PubkeyAuthentication yes`, `PasswordAuthentication no`, `KbdInteractiveAuthentication no`, `PermitEmptyPasswords no`, `PermitRootLogin no`, `AuthorizedKeysFile __PROGRAMDATA__/ssh/opencode_authorized_keys`) ; service `Running`/`Automatic`, port 22 en ecoute.
- Deux cles publiques autorisees, choisies par l'utilisateur : `SHA256:ZWsx+7po/CdObFasWnqsfQiG8C3fc1NeMt/uGS8moa0` (andrei.dinga-reassi@nrc-cnrc.gc.ca, `id_ed25519.pub`) et `SHA256:duUNU2ix/cxRmC1OegMC6j2upEcJbvu2uluni2MdvG8` (`audit-`, deja presents dans `.ssh\authorized_keys`). Aucune cle privee copiee.
- ACL du fichier de cles : heritage supprime, `BUILTIN\Administrators:(R)` et `NT AUTHORITY\SYSTEM:(R)` uniquement.
- Verification effective (`sshd -T`) : `pubkeyauthentication yes`, `passwordauthentication no`, `kbdinteractiveauthentication no`, `permitemptypasswords no`.
- Test local : `ssh -i ...\id_ed25519 admin.andre.dingarea@localhost "echo SSH_OK"` -> `SSH_OK` (code 1 du seulement à l'avertissement `known_hosts` redirige en stderr). Test depuis un hote externe non effectue.
- Commande a fournir au technicien : `ssh -L 18092:localhost:18092 <compte>@NRC063774.ds.nrc.ca`, puis `http://localhost:18092/`.
- Aucune exposition HTTPS, aucun changement de pare-feu, aucun mot de passe active, aucun secret ni IP dans les fichiers.

### Autorisation client -- Event 839191 -- NRC060556 (2026-12-08)
- Le client approuve le troubleshooting sur `NRC060556` (« at your convenience ») et annonce une migration Legacy -> SRN.
- La migration est une **declaration client**, pas une observation : aucune action de migration ne sera faite ici, ni aucun changement de position réseau de la cible.
- Seules les actions lecture seule Check/Status sont autorisees sur cette machine ; aucun cleanup, upgrade ou reboot.
- Mise a jour KBM+ non effectuee : VM KBM+ hors service et site non joignable ; le draft `docs\kbm-office-dispatch-update-draft.md` reste en attente du relais.

#### Resultat lecture seule -- NRC060556 (Event 839191)
- Check : `state=done`, verdict `ACTION_REQUIRED`, build **22631 (23H2)**, `freeGB=1570.0`, `status=Ready with warnings: Pending reboot`, hash local `3370C3FB...8C9936B`.
- Status : `state=done`, `targetState=REBOOT_PENDING`, `freeGB=1570.0`, hash local `224340D3...13A535DC`.
- Aucune action modifiante, aucun reboot, aucun upgrade. Migration Legacy -> SRN annoncee par le client, non executee ici et non generalisee a une autre machine.

### DISP-H25-006 -- identites nginx generees (2026-12-08)
- Liste fournie par l'utilisateur : Ahsan et Brian (portee declaree SNR/CORP seulement) ; Kevin, Derek, Hassan, Michel, Scott, Sean, Andrei (portee declaree LEGACY/SNR/CORP). La portee est **declaree**, non appliquee par le basic auth.
- 9 mots de passe aleatoires de 24 caracteres generes. Hashes nginx `{SHA}` (bcrypt indisponible, aucun paquet externe ajoute) dans `C:\ProgramData\nginx\conf\htpasswd`, ACL heredite supprimee, `SYSTEM:(R)` et `BUILTIN\Administrators:(R)` uniquement.
- Clairs dans `C:\Users\admin.andre.dingarea\AppData\Local\Temp\h25-credentials.txt`, ACL heredite supprimee, acces compte utilisateur et `SYSTEM` uniquement. Fichier a supprimer apres accusé de reception.
- Verification : 9 lignes dans chaque fichier, 0 ligne de hash invalide, 0 mot de passe en clair present dans htpasswd. Aucun secret ecrit dans le depot, le paquet ou ce journal.
- Correctif applique au generateur : ecriture avant verrouillage ACL (le premier essai avait verrouille avant ecriture et echoue).
- Fichier temporaire de clairs recupere par l'utilisateur puis **supprime** et verification `Test-Path=False`. Aucun secret residuel hors `htpasswd` (hashes uniquement).
- Question AD evaluee : nginx officiel Windows ne fait pas d'auth integree AD nativement. Voies possibles : `auth_request` vers un validateur LDAPS (nouveau service + compte de service + approbation), IIS Windows Auth + ARR (nouvelle pile, IIS non installe), module LDAP tiers (recompilation, exclue), SSO KBM (VM down), ou mTLS avec PKI. Aucune de ces voies n'est un simple parametre de configuration : mission d'architecture distincte si retenue.

### Decision client -- Event 839191 -- NRC060556 (2026-12-08)
- Adam Wills approuve le **reboot** de `NRC060556` et confirme que la station sera traitee par la migration Legacy -> SRN annoncee **au lieu d'un deploiement 25H2**.
- Par consequence : aucun upgrade, aucun finalize, aucun media 25H2 sur cette machine. Le reboot est la seule action modifiante autorisee.
- La migration sera une action future separate ; apres reboot, la position domaine de la cible devra etre reobservee avant toute autre intervention.

#### Reboot execute et verification -- NRC060556
- Premier essai via PsExec + `shutdown.exe /r /t 60 /c ...` : **echoue** (`PSEXEC_EXIT=-1`, PsExec a affiche son usage, conflit avec `/c` interprete comme option de copie). Aucun reboot demande, aucune machine touchee.
- Second essai via `shutdown.exe /r /t 60 /m \\NRC060556 /c Dispatch-reboot-Event-839191` : **SHUTDOWN_EXIT=0**. Hors ligne detecte au poll 8, de nouveau en ligne au poll 3. Preuve : `_work\console-web\reboot-NRC060556.log`.
- Apres reboot, Check/Status lecture seule : Check `done`, verdict `ACTION_REQUIRED`, `Ready with warnings: MECM client`, build 22631, `freeGB=1553.0`, hash `BC3A0B7F...F8837A8` ; Status `done`, `state=IDLE`, `No upgrade in progress`, hash `1C72833F...55FDE3`.
- Le reboot en attente est leve. Le nouvel avertissement `MECM client` est consigne tel quel, sans correction. Aucun upgrade, media ou finalize.
- Rapport client mis a jour : `_work\console-web\status-client-NRC060556-en.html`.

### Declaration -- NRC-065628 (2026-12-08, fil M24 remediation)
- Brian Fryer declare **43 GB libres** sur `C:\` de `NRC-065628` (valeur declarée par l'utilisateur, pas mesuree par Dispatch ; la feuille Zone 2 indiquait 23.1 GB).
- Andrei repond « en theorie, oui, ca suffit » et **demande** a Brian son « approval #1 to proceed with the troubleshooting first ».
- Le fil fourni ne contient **aucune reponse d'approbation de Brian**. Aucune action ne sera lancee sur `NRC-065628` avant clarification : soit confirmation de la reponse de Brian, soit autorisation directe de l'utilisateur pour le troubleshooting lecture seule.
- Aucune generalisation : cette machine reste a son palier observe/attendu, non encore sonde par la console.

#### Troubleshooting lecture seule -- NRC-065628 (autorisation directe de l'utilisateur)
- Check : `done`, verdict `ACTION_REQUIRED`, `Ready with warnings: Pending reboot`, build **22631 (23H2)**, `freeGB=42.6`, hash `401E20C7...AF43F9`.
- Status : `done`, `REBOOT_PENDING`, `freeGB=42.6`, hash `B00F38FD...5F24`.
- La valeur declaree par Brian (43 GB) est **coherente** avec la mesure (42.6 GB) ; la valeur de la feuille (23.1 GB) est donc perimee. Aucune modification, aucun reboot, aucun upgrade.
- Comme pour NRC060556, le build 22631 sort de la plage du package EKB (26100) : la voie 25H2 par enablement package ne s'applique pas.

#### Approbation #1 -- NRC-065628 (2026-12-08 14:46)
- Brian Fryer repond « Yes of course » a la question d'Andrei portant explicitement sur l'**approval #1 to proceed with the troubleshooting first**.
- Portee de l'accord : **troubleshooting**, c'est-a-dire les actions lecture seule deja executees (Check et Status). Cet accord ne mentionne ni reboot, ni nettoyage, ni upgrade.
- Aucune action modifiante ne sera executee sur `NRC-065628` sans une approbation explicite supplementaire (approbation #2). Le rapport client est mis a jour en consequence.

### Limites et ecarts
- Nettoyage disque et reboot de `NRC-023015` **non executes** : autorises en mission separes mais bloques par changement de reseau.
- Apres changement de reseau declare par l'utilisateur (position `WORKGROUP`), `NRC-023015` ne resolvait plus et TCP/445 etait ferme ; observation locale montrait encore `ds.nrc.ca`/`PartOfDomain=True` au moment du controle -> a re-sonder avant toute reprise.
- `sshd` present mais `Stopped`/`Manual`, sans configuration ni cle autorisee : tunnel SSH non active dans cette mission.
- Aucun media ISO telecharge, aucun push GitLab/GitHub, aucune page KBM+ publiee (VM down et site injoignable).

### Prochaine etape
1. Re-sonder la position operateur apres changement de reseau et retrouver une cible joignable.
2. H25-004 : nettoyage disque avec log avant/apres (`_work\console-web\cleanup-evidence.ps1`), puis reboot sur confirmation humaine explicite.
3. Rejouer Check/Status, puis dry-run ; viser `DRYRUN_OK` avant toute mission de deploiement reel.

*Rapport detaille : `docs\mission-DISP-H25-001-journal.md`. Missions ouvertes : DISP-H25-002/003/004.*
