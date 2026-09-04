# Journal de développement Dispatch

## 2026-09-03 — Démarrage

### Brief actif

- Source : `C:\TEMP\dispatch\CODEX-BRIEF.md` (10 379 octets).
- Décision : travailler uniquement depuis la copie locale sans `.git`; ne pas établir de connexion SSH directe vers KBM+ et ne pas cloner/pousser directement vers GitLab.
- Canal externe autorisé : `C:\TEMP\kbm-outbound` / `C:\TEMP\kbm-inbound`, avec le poste FST comme relais.

### Découverte de l'environnement

Commandes exécutées :

```powershell
whoami
hostname
Get-CimInstance Win32_ComputerSystem
ipconfig
git --version
node --version
npm --version
codex --version
ssh -V
winget --version
rg --files -uu
Get-ChildItem -Force
```

Résultats :

- Identité : `nrc0\opencode` sur `NRC0`.
- Appartenance : `WORKGROUP`, `PartOfDomain=False`.
- Réseau : `132.246.109.233/24`, passerelle `132.246.109.1`.
- Git : absent de la commande `PATH`.
- Node.js : `v24.19.0`; npm : `11.17.0`; Codex CLI : `0.153.0`.
- Client OpenSSH : `OpenSSH_for_Windows_10.0p2`; winget : `v1.29.290`.
- La copie locale contient les documents, scripts et artefacts annoncés dans le brief; elle ne contient pas de métadonnées `.git`.

Décisions :

- Traiter les fichiers explicitement signalés comme non suivis comme des artefacts à préserver.
- Examiner les documents d'architecture, de phases et de provisionnement ainsi que les scripts `lab-vm` avant toute modification.
- Consigner l'absence de Git comme écart de baseline; ne pas l'installer avant d'avoir évalué les scripts et le besoin réel.

### Requête PAT

- Fichier déposé : `C:\TEMP\kbm-outbound\req_pat.txt`.
- Le fichier demande au relais FST d'extraire le PAT `LegacyLaptop` sur KBM+ et de le
  retourner dans `C:\TEMP\kbm-inbound\pat.txt`.
- Aucun accès direct à KBM+ ou GitLab n'a été effectué.

### Analyse du projet

Commandes exécutées :

```powershell
Get-Content -Raw README.md, CLAUDE.md, JOURNAL.md et les documents d'architecture
Get-Content -Raw scripts\lab-vm\*.ps1
rg -n <motifs d'état et TODO> README.md JOURNAL.md CLAUDE.md docs scripts
Get-FileHash -Algorithm SHA256 <artefacts non suivis annoncés>
```

Constats :

- Dispatch est un orchestrateur PowerShell de déploiement distant avec rendu web local
  et signaux D-SIG; le modèle d'exécution cible charge les scripts `.txt` via IEX.
- Les documents placent le projet en Phase 0. Les validations de domaine, CB/CLM,
  HTTPListener, tunnel, diagnostic et premier signal D-SIG restent ouvertes.
- Les quatre scripts `scripts\lab-vm\*.ps1` administrent la VM à distance depuis le
  poste FST; ils ne constituent pas une vérification locale reproductible.
- Plusieurs fichiers annoncés dans l'architecture (`server.txt`, `deploy.txt`,
  `dsig_schema.json`, etc.) sont absents et `catalog.json` est vide.
- Les artefacts explicitement non suivis ont été préservés et leurs empreintes SHA-256
  relevées sans en modifier le contenu.

### Baseline locale

Commandes de collecte exécutées : cmdlets CIM, comptes/groupes locaux, réseau, services,
pare-feu, configuration/ACL OpenSSH et résolution des commandes installées. Aucun secret
n'a été lu.

Livrables créés :

- `BASELINE.md`
- `fixtures\lab-vm\dispatch-01.expected.json`
- `scripts\lab-vm\inspect-local.txt`
- `scripts\lab-vm\verify-local.txt`
- `scripts\lab-vm\README.md`

Décision : Git absent est un écart explicite, pas une raison de masquer l'état réel.
La fixture exige Git afin que la vérification reste en échec jusqu'à correction.

Vérification initiale : tous les contrôles ont réussi sauf `tools.git.present`, comme
attendu.

Correction :

```powershell
winget install --id Git.Git --exact --silent --accept-package-agreements --accept-source-agreements --disable-interactivity
```

- Git for Windows `2.55.0.3` installé avec succès.
- Une première relance depuis le processus existant ne voyait pas encore Git, car son
  `PATH` avait été hérité avant l'installation.
- `inspect-local.txt` reconstruit désormais le `PATH` Machine + User avant de résoudre
  les outils; cela rend le contrôle reproductible sans redémarrage de Codex.

### Traitement du PAT et blocage réseau

- `C:\TEMP\kbm-inbound\pat.txt` reçu (53 octets), lu une fois en mémoire sans affichage.
- Validation tentée avec `Invoke-RestMethod`, en transmettant le PAT uniquement dans
  l'en-tête `PRIVATE-TOKEN` en mémoire.
- Résultat : échec avant réponse GitLab, car le proxy configuré
  `proxy.paz.nrc.gc.ca` ne peut pas être résolu depuis cette VM.
- Nettoyage confirmé dans le bloc `finally` : `pat.txt` supprimé et variable effacée.
- Aucun token, fragment de token ou réponse sensible n'a été journalisé.
- Décision conforme au §5.3 : ne pas boucler sur le réseau direct; requête relais
  `C:\TEMP\kbm-outbound\req_validate_gitlab_pat.txt` déposée. Le retour attendu est
  `C:\TEMP\kbm-inbound\gitlab_pat_validation.txt`, limité aux métadonnées d'identité
  et de projet.

### Résultat de baseline

Commandes exécutées :

```powershell
$env:DISPATCH_ROOT = (Get-Location).Path
Get-Content .\scripts\lab-vm\verify-local.txt -Raw | Invoke-Expression
git --version
```

Résultat : les 24 contrôles passent et le script termine par `BASELINE=PASS`. Git est
résolu après rafraîchissement du `PATH` et rapporte `2.55.0.windows.3`.

### Sorties vers le relais

- Requête documentaire déposée dans
  `C:\TEMP\kbm-outbound\req_read_dispatch_docs.txt` pour `DISPATCH.md`, `ACCES.md`
  et la SOP de synchronisation du corpus.
- Paquet de commit en préparation dans
  `C:\TEMP\kbm-outbound\gitlab_commit`; il exclut volontairement le journal, le brief
  et tous les artefacts préexistants/non suivis.

### Retours du relais

- PAT confirmé valide par le poste FST : utilisateur GitLab ID 1038,
  `Andrei.Dinga-Reassi`; projet ID 3267, `fst / dispatch`, privé. Aucun token retourné.
- Premier paquet vérifié (5/5), appliqué et poussé sur `main` : commit `e510fcb`;
  `HEAD == origin/main` confirmé par le relais.
- Documents lus depuis `kbm-inbound` : `DISPATCH.md`, `ACCES.md` et
  `CORPUS-SYNC-SOP.md`.
- Gouvernance confirmée : édition dans `/srv/kbm-office/docs`, build Zensical,
  validation, copie dans `kbm-shared`, contrôle des données sensibles, commit et push
  GitHub par le relais.

### Poursuite Phase 0

Décision : appliquer « MWE First » et « One Fact Per Step » de la documentation. Le
premier incrément est un HTTPListener limité à `localhost`, avec routes `/` et
`/health`, chargé depuis `server.txt` par IEX. Aucun déploiement cible ni contournement
de contrôle de sécurité n'est effectué.

Fichiers ajoutés :

- `server.txt`
- `scripts\lab-vm\test-http-listener.ps1` (harnais local de développement seulement)

Validation exécutée :

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\lab-vm\test-http-listener.ps1
```

Résultat : `HTTP_MWE=PASS`; serveur lié à `http://localhost:18080/`, trois requêtes
traitées, puis arrêt propre. Le port de test évite le port nominal 8080.

Paquet d'intégration déposé dans
`C:\TEMP\kbm-outbound\gitlab_commit\phase0_http_mwe` avec `APPLY.md`, message de
commit, deux fichiers sous `files/` et `SHA256SUMS.txt`. Une dernière exécution des
contrôles de machine termine par `BASELINE=PASS`.

### Demande de miroir GitLab vers GitHub

À la demande de l'utilisateur, préparation d'un miroir unidirectionnel régulier de
`fst/dispatch` vers le dépôt GitHub privé `symbioticode/dispatch`.

Choix d'architecture : exécution horaire sur KBM+ par le relais, car cet hôte possède
l'accès GitLab et peut conserver la clé GitHub sans transférer de clé privée par
`C:\TEMP`. La synchronisation couvre les branches et tags et utilise `--prune`; les
refs internes propres à GitLab ne sont pas copiées.

Fichiers déposés :

- `C:\TEMP\kbm-outbound\req_setup_github_dispatch_mirror.txt`
- `C:\TEMP\kbm-outbound\github_dispatch_mirror\mirror-dispatch.sh`
- unités systemd service/timer associées.

La requête exige : dépôt GitHub privé, clé Ed25519 dédiée avec écriture, clé privée
conservée uniquement dans `/home/admin/.ssh`, premier sync vérifié et timer horaire
actif. Aucun PAT ni contenu de clé privée n'est inclus.

Précision utilisateur : la clé publique complète doit être retournée localement. La
requête demande désormais `C:\TEMP\kbm-inbound\github_dispatch_mirror_ed25519.pub` en
plus de la confirmation et de l'empreinte. La clé privée ne transite toujours pas.

### Capability baseline 0

Instruction active récupérée depuis
`C:\TEMP\kbm-inbound\20260903-174220_CODEX-PROMPTS-roadmap.md` (21 911 octets,
SHA-256 `C643E14B65BF2DCF737262079E32839FF68861CEE6A69770C9B359501A56EE0F`).
Seule la Phase 1 est exécutée; `deploy.txt`, `catalog.json`, `BASELINE.md`,
`inspect-local.txt` et `verify-local.txt` ne sont pas modifiés.

Commande principale :

```powershell
Get-Content .\scripts\lab-vm\capability-probe.txt -Raw | Invoke-Expression
```

Observation du 2026-09-03 à 21:52:09Z :

- Exécution comme `NRC0\opencode`, `FullLanguage`; pas de test SYSTEM.
- Le JSON achevé prouve l'exécution IEX du fichier `.txt` pour ce run.
- Aucun service/processus ne correspond à `CbDefense`, `CbProtection`,
  `CarbonBlack` ou `Confer`. Résultat marqué à confiance limitée : impossible de
  conclure à l'absence générale d'EDR ou d'attribuer ce constat au seul WORKGROUP.
- HTTPListener a ouvert puis fermé correctement un port localhost haut aléatoire.
- winget est présent dans le profil WindowsApps; `msstore` est listé et une recherche
  exacte Calculator a réussi (code 0), sans téléchargement ni installation.
- PsExec reste `N/A - to be tested node-to-target`.
- Contexte AppX : utilisateur réel `NRC0\opencode`, pas SYSTEM.
- Proxy : `ProxyEnable=1`, mais ni PAC ni serveur proxy n'est exposé sous HKCU;
  WinHTTP est en accès direct. Une recherche HKU de `accelerated_pac_base.pac` ne
  trouve rien et `proxy.paz.nrc.gc.ca` ne se résout pas. Le PAC communiqué n'est donc
  pas affirmé comme configuration effective de ce profil.

Livrables : `scripts\lab-vm\capability-probe.txt`,
`fixtures\lab-vm\capability-baseline-0.expected.json` et
`docs\CAPABILITY-BASELINES.md`.

### Phase 3 - UI et orchestration locale

`server.txt` etendu avec `/catalog`, `/deploy` asynchrone et `/status/{jobId}`, en
conservant `/health`. Test local de bout en bout : `UI_DRYRUN=PASS`, score D-SIG 95,
signal retrouve et etat terminal `success`; aucun MSI lance.

### Win32 deploy phase - Cisco and Entrust

References recuperees depuis KBM+ :

- `20260903-175914_FST_Remote_App_Deployment_Procedure_v1.0.docx`, 26 038 octets,
  SHA-256 `A7C31BA77A25A83257528974A0D306517674657057098316CE4F0DE62D91699F`.
- `20260903-175939_Check-Install-CiscoVPN.ps1`, 13 984 octets,
  SHA-256 `DC5D13357BDB7725B507E3A67BDA7D0088E84C54934A66584EF64A817E8D0252`.

Winget searches executed with source agreements accepted and no installation:

- `winget search --query 'Cisco Secure Client'`: no package, exit `-1978335212`.
- `winget search --query 'Cisco AnyConnect'`: no package, same exit.
- `winget search --query 'Entrust Certificate Identity'`: no package, same exit.

Decisions:

- Both catalog entries have `wingetId: null`; no package identifier is invented.
- Cisco detects both current `Cisco Secure Client` and legacy `Cisco AnyConnect Secure
  Mobility Client` registry display names. The approved reference establishes the
  `5.1.x` branch, represented by prefix matching `5.1.`. The exact MSI release and
  filename remain staging inputs to confirm.
- Entrust remains a rejected placeholder until its approved display name, version,
  MSI and silent behavior are known. The script fails before action if these inputs
  are absent.
- Cisco VPN XML profile hash synchronization is not folded silently into the generic
  installer. It is recorded as a Cisco-specific TODO until approved profile files are
  supplied; the old script's direct GitHub download is not ported.
- User confirmation: the former public `whiteex3/cisco` repository has been removed
  from public view. It is explicitly marked retired in the catalog and is neither
  referenced nor queried by `deploy.txt`; only an approved pre-staged MSI is allowed.
- Win32 coverage uses the documented temporary neutral rule: 100 only after registry
  confirmation, otherwise 0, with flag/TODO `WIN32_COVERAGE_TODO`.

DryRun validation on dispatch-01:

- ASCII source and PowerShell syntax: PASS.
- Cisco absent simulation: `dry-run-msiexec`, D-SIG score 95/EXCELLENT, JSON and HTML
  produced; no executable launched.
- Cisco `5.1.11.33` simulation: already current, method `none`, JSON and HTML produced.
- Entrust without approved expected version: rejected with the expected explicit error.
- Outputs are under ignored `_work\deploy-dryrun-*`; no Cisco/Entrust package was
  downloaded or installed and no remote target was contacted.

Livrables: `scripts\endpoint-setup\deploy.txt` and updated `catalog.json`.


Publication KB préparée :

- `C:\TEMP\kbm-outbound\kb_publish\dispatch-baseline-section.md`
- `C:\TEMP\kbm-outbound\req_write_dispatch_baseline.txt`

### Validation wingetId null - 2026-09-04

DryRun Cisco lance via UI et API HTTP. Le premier controle a revele deux lacunes :
deploy.txt gardait ses logs uniquement en memoire, et /status serialisait les lignes
Get-Content comme objets PowerShell enrichis. Correctifs limites a deploy.txt et au
relais /status de server.txt.

Resultat final : score D-SIG 95, method_used=dry-run-msiexec-direct,
method_path=direct_no_winget_id, winget_attempted=false,
winget_outcome=not_configured, drapeau WINGET_NOT_CONFIGURED. Les logs /status
et le HTML contiennent winget skipped: no confirmed package id; aucune trace de
tentative, timeout ou echec winget. Aucun MSI execute.

Le harnais scripts\lab-vm\test-dispatch-ui.ps1 utilise maintenant un processus serveur
identifie et arrete explicitement, evitant le blocage de Stop-Job sur HttpListener.

### Etat de phase et preparation du staging - 2026-09-04

La Phase 3 est fonctionnellement terminee sur dispatch-01 : l'UI locale, le relais
HTTP asynchrone, le suivi de statut et le DryRun Cisco de bout en bout sont valides.
Le projet est maintenant en transition vers la Phase 4, sans deploiement reel effectue.

Le partage logiciel vise pour le staging est
`\\NRC063774.ds.nrc.ca\NRC-Software` (lecteur `Z:` dans la console interactive). Le
mappage apparait `OK` dans cette console, mais il n'est pas visible dans le contexte
d'execution Codex et l'acces UNC y retourne `Access is denied`. Cette difference de
jeton/session doit etre resolue avant tout staging automatise par Dispatch. En attendant,
un technicien peut copier manuellement les MSI approuves vers le dossier local ignore
`packages\`; aucun MSI proprietaire ne doit entrer dans Git ou dans un paquet outbound.

Prerequis restant avant un essai reel : identifier le poste operateur et la cible,
confirmer les chemins et versions MSI approuves pour Cisco et Entrust, repeter la
baseline de capacite au palier cible, puis valider explicitement le staging et
l'execution `msiexec`. Entrust reste incomplet et ne doit pas etre presente comme pret.
