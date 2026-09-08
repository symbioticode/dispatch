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
- Réseau : hote canonique `dispatch-01`; adresse et passerelle conservees hors documentation versionnee.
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

### Phase 4 - staging option B et cibles baseline 1 - 2026-09-04

Le poste operateur provisoire est dispatch-01. Deux cibles Legacy Cisco ont ete
identifiees : `NRC023496` et `NRC023437`. Leurs adresses IP ne sont pas inscrites dans
le code versionne; les hostnames sont les identifiants canoniques.

Le partage est accessible dans la session interactive actuelle via `Z:`, mappe hors
domaine. L'UNC par hostname ne sera reteste qu'apres integration a `ds.nrc.ca`.
L'architecture reste l'option B : `sync-packages.txt` valide le catalogue et chaque
SHA-256 a la source, copie vers `packages\` local via un fichier temporaire, reverifie
le hash, puis publie sans jamais ecraser une destination differente. `deploy.txt` ne
lit jamais directement le partage.

Le catalogue partage confirme Cisco Secure Client `5.1.1.42` et `5.1.2.42`. Aucun
paquet Entrust n'est present : son MSI, sa version et son chemin restent non confirmes.
La baseline 1 doit utiliser le meme `capability-probe.txt` sur chaque cible, via un
chemin d'execution distant explicitement autorise. Aucun shell, binaire ou MSI n'a ete
execute sur une cible au moment de cette mise a jour.

Validation locale du staging : DryRun PASS avec 4/4 fichiers source controles, puis
copie reelle vers `packages\` avec 4/4 SHA-256 reverifies. Un second passage a ignore
les 4 fichiers identiques, confirmant l'idempotence et l'absence d'ecrasement. Les
binaires locaux restent gitignored. Cisco utilise maintenant le chemin local confirme
de `5.1.2.42`; le serveur UI ne remplace plus ce chemin par `C:\staged`.

Preparation baseline 1 : les deux cibles repondent au reseau sur ICMP, SMB 445 et RPC
135 lorsque les adresses fournies sont utilisees comme donnees d'execution. Les partages
administratifs sont presents et sont devenus accessibles apres enregistrement temporaire
des identifiants FST dans Windows Credential Manager. Depuis le palier hors domaine, les
hostnames ne se resolvent pas et aucun PsExec approuve n'est installe. Le probe n'a donc
pas encore ete execute a distance. `run-capability-baseline-remote.txt` a ete ajoute en
DryRun par defaut; il conserve le hostname canonique et accepte une adresse de connexion
uniquement comme variable d'execution transitoire hors domaine.

La tentative de recuperer PsExec64 depuis la source Microsoft Sysinternals officielle a
echoue avant creation du fichier : le PAC configure pointe vers
`proxy.paz.nrc.gc.ca`, qui ne se resout pas a ce palier. Aucun binaire non verifie n'a
ete utilise. Une copie Microsoft signee doit etre fournie par le relais puis controlee
avec `Get-AuthenticodeSignature` avant la baseline distante.

Le relais a ensuite fourni PsExec64 officiel. Validation locale : SHA-256
`EDFAE1A69522F87B12C6DAC3225D930E4848832E3C551EE1E7D31736BF4525EF`, signature
Authenticode `Valid`, signataire Microsoft Corporation. Le runner a stage uniquement
`capability-probe.txt`, l'a execute sous SYSTEM et a rapatrie le JSON sur les deux
cibles. Aucun installateur n'a ete execute.

Baseline 1 commune : FullLanguage, IEX et HTTPListener fonctionnels, aucun nom connu
Carbon Black detecte avec confiance limitee, winget non resolu sous SYSTEM. Difference
observee : NRC023496 utilise le proxy WinHTTP `proxy.paz.nrc.gc.ca:8080` avec liste de
contournement; NRC023437 rapporte un acces WinHTTP direct. Les JSON bruts sont dans
`_work\baseline-1`; l'observation versionnable est
`fixtures\legacy\capability-baseline-1.expected.json`.

Le partage logiciel contient maintenant 13 fichiers hashes et quatre produits. Le
staging a copie et reverifie les neuf ajouts, dont Entrust 11.0.1.42, `NRC.mst` et le
pack langue francais. Entrust est lie a son MSI et au transform, mais garde le statut
`staged-detection-pending`; un essai reel est bloque tant que le DisplayName et la
DisplayVersion Uninstall ne sont pas observes. DryRun Entrust : PASS.

### Correctif canal PsExec apres arret pilote - 2026-09-04

Le premier appel reel sur NRC023437 avait ete construit ad hoc; aucun script versionne
ne contenait cette commande. Le payload passe a `powershell.exe -Command` n'avait pas
conserve ses guillemets externes lors de la reconstruction de ligne de commande par
PsExec. L'affectation distante de `DISPATCH_ROOT` a donc ete analysee comme une commande
et l'execution s'est arretee avant `deploy.txt` et `msiexec`.

Le canal est maintenant formalise dans
`scripts\endpoint-setup\run-deploy-remote.txt`. Il ajoute au parametre `-Command` des
guillemets doubles litteraux autour du payload complet, tandis que les valeurs des
variables d'environnement restent entre guillemets simples dans le payload. Aucun
appel de methode .NET sur une chaine n'est utilise. Le mode par defaut
`validate-command` ne charge jamais `deploy.txt`; le mode reel exige en plus une
confirmation liee au hostname et a l'appId.

Test inoffensif sur NRC023437 sous SYSTEM : PASS, code PsExec 0. Valeur attendue et
observee identiques : `C:\support\fstinstall\dispatch`; aucun backslash perdu, aucune
erreur de parsing, aucun fichier cree sur la cible, aucun `deploy.txt` ou `msiexec`
execute. Resultat separe :
`_work\pilot-NRC023437-stepC-fix-validation.json`. Le rapport d'echec original reste
inchange. Aucune nouvelle tentative de l'etape C n'a ete effectuee.

### Reprise pilote Cisco NRC023437 - 2026-09-04

Apres nouvelle autorisation humaine explicite, le canal corrige a lance une seule fois
`deploy.txt` sous SYSTEM. Le MSI pre-stage avait le SHA-256 attendu. Le registre apres
execution contient `Cisco Secure Client - AnyConnect VPN ` version `5.1.2.42`, et le
D-SIG porte `real_deployment=true`, methode `msiexec-direct`, score 95.

Le cycle n'est toutefois pas declare complet : `Invoke-DispatchProcessWithTimeout` n'a
pas conserve le code de sortie du processus MSI. Le journal contient `msiexec failed
with exit code .` et le D-SIG `action_exit_code=null`, malgre la detection registre.
La collecte post-install en lecture seule a ensuite ete tronquee dans la sortie PsExec
avant les donnees services/profils. La version registre est donc confirmee, mais les
services Cisco, les profils et le fonctionnement VPN ne le sont pas.

Conformement a la regle d'echec, aucune nouvelle tentative, correction automatique,
desinstallation ou restauration n'a ete effectuee. Les artefacts D-SIG/HTML ont ete
rapatries sous `_work\pilot-NRC023437-real-20260904-172649`; le rapport structure est
`_work\pilot-NRC023437-cycle-result-20260904.json`. Decision humaine requise avant toute
commande cible supplementaire.

### Correction instrumentation et verification D complete - 2026-09-04

Diagnostic local confirme : apres `Start-Process -PassThru`, le `Wait-Process` separe
attendait correctement, mais le processus termine n'etait plus retourne par
`Get-Process` et l'objet initial gardait `ExitCode=$null` sous PowerShell 5.1. Le log
etait emis apres l'affectation, mais cette affectation recevait deja la valeur nulle.
La serialisation JSON etait correcte : elle exposait fidelement `null`.

Correction dans `deploy.txt` : msiexec utilise une fonction dediee avec
`Start-Process -Wait -PassThru`, puis lit `ExitCode` sur l'objet termine. Validation
locale sans MSI : 0, 1641, 3010 et 1603 captures exactement. Le chemin winget conserve
son timeout distinct. Le code MSI du deploiement deja effectue ne peut pas etre
reconstruit retrospectivement et reste donc `null` dans son rapport historique.

Le nouveau `verify-cisco-remote.txt` ne transporte plus le JSON sur stdout. Il ecrit
le resultat dans `C:\support\fstinstall\verify-cisco-result.json`, attend le code 0 de
PsExec, puis le rapatrie avec `Copy-Item`. Verification en lecture seule sur NRC023437 :
Cisco Secure Client - AnyConnect VPN 5.1.2.42 present; service `csc_vpnagent` Running,
StartMode Auto; repertoire de profils moderne present. Aucun profil VPN XML n'est
installe; seul `AnyConnectProfile.xsd` est present. Aucun profil approuve n'avait ete
defini ou inclus dans le cycle.

Conclusion separee : le coeur Cisco 5.1.2.42 et son agent VPN sont confirmes sains.
La disponibilite VPN bout en bout reste non confirmee faute de profil XML approuve et
de test utilisateur. Aucun redeploiement, redemarrage de service, rollback ou acces a
NRC023496. Rapport :
`_work\pilot-NRC023437-instrumentation-and-state-closure.json`.

Decision humaine finale : l'installation Cisco sur NRC023437 est acceptee comme
reussie et le processus Dispatch Win32 est valide pour ce pilote. Le perimetre accepte
est le client de base 5.1.2.42 avec `csc_vpnagent` Running/Auto. Le profil XML et la
connexion VPN interactive n'etaient pas dans ce perimetre et ne sont pas presentes
comme validees. L'anomalie historique `action_exit_code=null` reste visible; son
correctif prospectif est valide localement sur 0, 1641, 3010 et 1603.

Observation versionnable :
`fixtures\legacy\NRC023437-cisco-pilot-result.expected.json`. Aucun nouveau
deploiement n'est autorise implicitement par cette confirmation.

### Ecart GitLab/GitHub avant publication Phase 5 - 2026-09-04

GitHub `symbioticode/dispatch` est a `3a7a051`. Aucun nouveau push GitHub n'est
effectue dans cette session. Une lecture GitLab non interactive sans secret n'a pas
retourne de HEAD; l'etat est donc etabli depuis la derniere confirmation inbound.
Cette preuve donne GitLab HEAD `497dcda` apres `a187c2a` pour Phase 3 et la mise a jour
ARCH. Les hashes GitLab et GitHub ne sont pas directement comparables, car le relais
recree les commits en appliquant les paquets.

Ecart fonctionnel minimal confirme : GitLab ne dispose pas encore de la confirmation
d'integration de `29b0ee3` (staging option B et baseline 1) ni de `3a7a051` (pilote
Cisco reel et correctifs d'instrumentation). Inversement, GitLab contient la mise a
jour ARCH `497dcda`, absente de l'historique GitHub local. Une demande de comparaison
HEAD/log a ete deposee dans outbound pour obtenir l'etat GitLab live avant toute
nouvelle synchronisation GitHub.

Le paquet consolide `phase4_phase5_complete` couvre tous les fichiers versionnables
des phases 4 et 5. Les JSON bruts cibles restent sous `_work`; seules les fixtures de
synthese non sensibles sont proposees au commit. Aucun MSI, MST, EXE, secret ou IP de
connexion n'est inclus.

### Pont UI vers canal distant - Tache 1 - 2026-09-04

`server.txt` distingue maintenant trois types de jobs : `local-deploy`,
`remote-channel-validation` et `remote-deploy`. `DRYRUN-LOCAL` ou le hostname local
conservent le chemin direct vers `deploy.txt`; tout autre hostname canonique passe par
`run-deploy-remote.txt`. Une execution distante reelle exige en plus la confirmation
exacte `DEPLOY:<hostname>:<appId>` au niveau de l'API.

Les deux garde-fous distants restent independants. Le bouton de validation utilise
`validate-command` et ne charge pas `deploy.txt`. Le bouton Deploy avec DryRun transmet
ensuite `DISPATCH_REMOTE_DRY_RUN=true`; le runner stage les fichiers valides puis lance
la logique applicative sous SYSTEM sans executer l'installateur. Le runner ne rapatrie
que les rapports crees apres le debut du job, afin d'eviter d'associer un ancien D-SIG.

Validation sur la seule cible `NRC023496` : canal PASS avec marqueur
`DISPATCH_CHANNEL_RESULT=PASS`, puis DryRun applicatif PASS via POST `/deploy`, type
`remote-deploy`, D-SIG 95, `real_deployment=false`, methode
`dry-run-msiexec-direct`, `winget_attempted=false`. Aucun `msiexec` ni autre action
d'installation n'a ete execute. Le detail brut contenant l'adresse de connexion reste
local sous `_work`; la synthese versionnable est
`fixtures\legacy\NRC023496-ui-remote-bridge.expected.json`.

Arret volontaire avant la Tache 2, et donc avant son etape A. Aucune operation sur
`NRC023437`, aucun commit et aucun push.

### Pilote NRC023496 - Etape A - 2026-09-04

Apres autorisation humaine explicite, releve prealable en lecture seule sous SYSTEM.
Les vues Uninstall HKLM 64 bits et WOW6432Node ne contiennent aucune entree dont le
DisplayName correspond a Cisco Secure Client ou Cisco AnyConnect. Aucun service parmi
`vpnagent`, `csc_vpnagent`, `acwebsecagent`, `csc_iseagent`, ni aucun service dont le
nom affiche ou le chemin correspond a Cisco Secure Client/AnyConnect, n'a ete trouve.

Conclusion limitee aux criteres observes : Cisco Secure Client est considere absent
avant action. Aucun staging, MSI, changement applicatif ou acces a `NRC023437`.
Releve versionnable :
`fixtures\legacy\NRC023496-cisco-preinstall-20260904T221240Z.json`.

Arret obligatoire apres l'etape A. L'etape B, DryRun cible declenche depuis l'UI,
attend une nouvelle confirmation humaine explicite.

### Pilote NRC023496 - Etape B - 2026-09-04

Apres confirmation humaine, DryRun cible lance par le chemin complet UI POST
`/deploy` vers `run-deploy-remote.txt`, puis `deploy.txt` sous SYSTEM. Job de type
`remote-deploy` termine PASS. Le D-SIG donne 95, `dry_run=true`,
`real_deployment=false`, aucune version avant action et version attendue simulee
`5.1.2.42` apres decision.

Le chemin de decision concorde avec l'etape A : winget non tente car aucun ID confirme
(`winget_outcome=not_configured`), methode `dry-run-msiexec-direct`, chemin
`direct_no_winget_id`. Aucun installateur n'a ete execute. Synthese versionnable :
`fixtures\legacy\NRC023496-cisco-stepB-dryrun-20260904T221558Z.json`.

Arret obligatoire avant l'etape C. Le deploiement reel exige maintenant une
autorisation humaine recente et sans ambiguite visant explicitement `NRC023496`.

### Pilote NRC023496 - Etape C - 2026-09-04

Autorisation humaine explicite recue pour le deploiement reel. Une seule requete UI
POST `/deploy` a lance la chaine distante sur `NRC023496`, application Cisco Secure
Client 5.1.2.42, avec `dry_run=false` et confirmation cible/application exacte.

Resultat brut : job `remote-deploy` success, methode `msiexec-direct`, winget non
tente, code de sortie MSI reel `0`. La verification registre integree a `deploy.txt`
observe la version `5.1.2.42` apres action. D-SIG 95 avec
`real_deployment=true`. Le JSON D-SIG et le rapport HTML ont ete rapatries localement
dans `_work\pilot-NRC023496-stepC-real-20260904-181746\output`.

Aucune seconde tentative ni correction automatique. Synthese versionnable :
`fixtures\legacy\NRC023496-cisco-stepC-real-20260904T221801Z.json`.
Arret obligatoire avant l'etape D; services et profils restent a verifier en lecture
seule apres nouvelle confirmation humaine.

### Pilote NRC023496 - Etape D et cloture - 2026-09-04

Verification finale autorisee et executee avec `verify-cisco-remote.txt`. Le JSON a
ete ecrit sur la cible puis rapatrie, sans transport du payload par stdout et sans
troncature. Les deux entrees Uninstall observees concordent sur Cisco Secure Client -
AnyConnect VPN version `5.1.2.42`. Le service reel `csc_vpnagent` est `Running`, avec
demarrage `Auto`.

Le repertoire moderne de profils existe, mais il contient uniquement
`AnyConnectProfile.xsd`; aucun profil VPN XML n'est present. Aucun profil approuve
n'etait defini dans le catalogue ou inclus dans le deploiement. La connexion VPN de
bout en bout n'a donc pas ete simulee ou declaree validee; elle necessite un profil
approuve et un test par un technicien avec ses propres identifiants.

Conclusion du cycle A-D : installation du client Cisco de base et de son agent
confirmee complete et coherente. Limitation connue sur le profil VPN, qui ne remet pas
en cause le perimetre du paquet installe mais interdit de revendiquer une connectivite
VPN bout en bout. Aucun retry, rollback, uninstall, correction automatique ou acces a
`NRC023437`. Synthese complete :
`fixtures\legacy\NRC023496-cisco-pilot-result.expected.json`. Detail brut local :
`_work\pilot-NRC023496-stepD-20260904\verify-cisco-result.json`.

### Publication et comparaison de contenu GitHub/GitLab - 2026-09-04

Le paquet `phase4_phase5_complete` contient l'ancien `server.txt` et aucune fixture
NRC023496. Un paquet incrementiel `phase5_ui_remote_nrc023496` est donc prepare avec
le pont UI distant, ses ajustements runner/deploy/test, les fixtures A-D et la synthese
du second pilote. Les fixtures NRC023437 ne sont pas dupliquees.

La lecture GitHub live par SSH a echoue (`Permission denied (publickey)`), mais la
reference locale `origin/main` et le HEAD restent tous deux a `3a7a051`; la chaine de
15 commits demandee est donc disponible localement seulement jusqu'a ce commit. La
comparaison de contenu utilise les fichiers de chaque commit GitHub, les manifestes
des paquets et les confirmations d'application du relais GitLab a `244c746`.

Correspondances de contenu confirmees malgre les hashes recrees : GitHub `51d26c3`
vers GitLab `defe4d1` (baseline hors domaine), `69ec36f` vers `4a5ed43` (deploiement
Win32), `5e417d3` vers `a187c2a` (UI DryRun locale), et `3a7a051` vers `244c746`
(premier pilote Cisco). GitLab contient en plus les commits ARCH `16fca78`, `33bb40c`
et `497dcda`, absents du HEAD GitHub local.

Une contradiction reste ouverte pour GitHub `29b0ee3`. Son contenu comprend notamment
`sync-packages.txt`, `run-capability-baseline-remote.txt` et la fixture baseline 1.
Le relais indique simultanement que `phase4_phase5_complete` est pret mais non applique;
la confirmation de `244c746` ne liste que les huit fichiers du premier pilote. Aucun
commit distinct correspondant au paquet `phase4_staging_baseline1` n'apparait dans la
chaine GitLab fournie. Ce sous-ensemble est donc classe `GitHub-only non confirme sur
GitLab` jusqu'a verification directe de l'arbre GitLab, et non presume present.

Conclusion : les depots divergent dans les deux directions en contenu; aucun n'est un
sur-ensemble strict prouve de l'autre. Aucun merge, force-push ou push n'a ete tente.
Le rapport et une demande de verification de l'arbre GitLab sont transmis par
`kbm-outbound`.

### UI versionnee et catalogue visible - 2026-09-04

L'UI servie sur le port 8080 provenait encore d'un ancien processus PowerShell charge
avant l'integration du canal distant. Le fichier `server.txt` etait plus recent que la
page en memoire. L'ancien listener a ete remplace par la version `0.6.0`, Phase 5.
La route `/health` publie maintenant explicitement `version=0.6.0` et `phase=5`; la
page affiche la meme version et le bouton distinct `Validate remote channel`.

Le catalogue Dispatch expose maintenant les quatre applications presentes dans le
catalogue de staging approuve. Cisco et Entrust restent selectionnables. Nextcloud est
visible mais desactive tant que DisplayName/DisplayVersion n'ont pas ete observes sur
une cible. Microsoft Teams est visible mais desactive car son payload est un EXE et la
chaine generique actuelle ne fournit qu'un fallback MSI valide. L'API refuse aussi ces
deux applications non pretes, afin que la restriction ne repose pas uniquement sur le
navigateur.

Le harnais local verifie : version/phase de `/health`, quatre entrees catalogue, deux
entrees non pretes, refus HTTP 400 de Nextcloud, marqueur du canal distant et flux
Cisco DryRun D-SIG 95. Le serveur actif expose bien quatre applications et le pont
distant. Aucun deploiement supplementaire n'a ete lance.

### Correctif isolation de cible UI 0.6.1 - 2026-09-04

Un essai utilisateur Entrust demandait `NRC063774`, `dryRun=false`. Le serveur 0.6.0
avait herite de l'override de connexion transitoire utilise auparavant pour
`NRC023496`; comme il ne redefinissait cette variable que lorsque le hostname
correspondait, le processus enfant a reutilise la valeur heritee et PsExec a contacte
la mauvaise cible. Le runner a pu restager `catalog.json`, `deploy.txt` et le MSI
Entrust sur NRC023496. Aucune installation Entrust n'a eu lieu : `deploy.txt` a refuse
le statut `staged-detection-pending` avant `msiexec`, avec code distant 1.

Le listener 8080 a ete arrete pendant la correction. En version 0.6.1, chaque job
distant affecte toujours `DISPATCH_TARGET_CONNECTION` : override uniquement lorsque
son hostname configure correspond exactement, sinon hostname demande lui-meme. Un
override herite ne peut plus traverser une cible differente. Les sorties PsExec
remplacent aussi toute adresse de connexion transitoire par le hostname canonique.

Le garde de statut est maintenant dans POST `/deploy` avant creation du processus :
une application autre que `staged-local` ne peut pas lancer un deploiement reel. Dans
l'UI, decocher DryRun sur Entrust desactive egalement Deploy et explique le blocage.
Le harnais confirme le refus HTTP 400 de l'essai Entrust reel avant tout canal distant.

### Adresse de connexion hors domaine - UI 0.6.2 - 2026-09-04

La validation suivante vers `NRC063774` a echoue normalement sur la resolution du nom :
hors domaine, le hostname canonique n'est pas resolvable sans une adresse de transport.
Le job est passe de `running` a `failure` apres la fin de PsExec. L'erreur anterieure
sur le hostname canonique ne figurait pas dans le fichier de ce job; l'UI affichait
encore temporairement les lignes du job precedent avant le premier polling.

La version 0.6.2 ajoute un champ `Connection address (runtime only, optional)`. Le
hostname reste l'identite versionnable et rapportee; l'adresse est transmise uniquement
au processus enfant, n'est pas stockee dans `job.json`, et est remplacee par le hostname
dans les logs. Sans valeur, le serveur tente le hostname. Les logs sont maintenant
vides des le lancement d'un nouveau job pour eviter tout melange visuel.

### Resultat distant inaccessible au serveur - UI 0.6.3 - 2026-09-04

Le DryRun Entrust sur `NRC063774` a termine avec PsExec 0 et les marqueurs
`DISPATCH_REMOTE_SIGNAL` puis `DISPATCH_REMOTE_RESULT=SUCCESS`. Le D-SIG recupere sans
relancer le job confirme `dry_run=true`, `real_deployment=false`, methode
`dry-run-msiexec-direct`, version simulee `11.0.1.42` et score 95.

Le statut UI indiquait pourtant failure : le serveur avait ete lance avec
`DISPATCH_OUTPUT_DIR=C:\Windows\TEMP`, dossier dans lequel le runner pouvait copier le
rapport mais que le processus HTTP ne pouvait pas enumerer. La version 0.6.3 utilise
desormais `_work\dispatch-output` par defaut. Pour un job distant, le marqueur terminal
du runner fait aussi autorite si le D-SIG ne peut pas etre relu localement; ce marqueur
n'est emis qu'apres copie reussie. Aucun second DryRun distant n'a ete lance.

## Sprint 1 - baselines, catalogue type et gouvernance - 2026-09-07

- Travail isole dans un worktree propre base sur le GitLab canonique importe,
  `87b06eb`; le checkout historique et sale dans `C:\TEMP\dispatch` reste intact.
- `docs/CAPABILITY-BASELINES.md` refondu sur deux axes independants : position
  domaine de l'operateur et position domaine de la cible. L'angle mort principal
  reste operateur `ds.nrc.ca` vers cible `ds.nrc.ca`, reserve a dispatch-02.
- Les deux fixtures existantes sont re-etiquetees sans reecrire leurs observations.
  La baseline cible ds.nrc.ca indique maintenant son biais de preparation manuelle;
  une capture post-reimage vierge est a faire lorsqu'une machine adaptee existe.
- GitLabC depuis dispatch-01 : DNS, TCP/443 et page HTTPS disponibles. Le droit Git
  de lecture n'a pas ete affirme car `ls-remote` demandait le gestionnaire local
  d'identifiants. Aucun push GitLab n'a ete tente.
- Decision winget : politique desactivee pour le cycle actif. Aucun deploiement
  SYSTEM de bout en bout ne le valide, contrairement au staging MSI Cisco valide
  sur deux pilotes.
- `catalog.json` passe au schema 2 avec installateur type (`msi`, `exe`, `msix`),
  arguments silencieux et detection parametree (`registry`, `fileVersion`, `script`).
  Cisco et Entrust conservent leur chemin MSI; Teams valide le chemin de decision
  EXE uniquement en DryRun et reste bloque faute d'arguments silencieux approuves.
- DryRuns locaux PASS pour Cisco, Entrust et Teams. Methodes D-SIG observees :
  `dry-run-msi-direct`, `dry-run-msi-direct`, `dry-run-exe-direct`; winget porte
  explicitement `policy_disabled`.
- `run-deploy-remote.txt` stage desormais le paquet type et son transform optionnel.
- `run-capability-baseline-remote.txt` utilise la meme enveloppe de guillemets
  externes que le canal de deploiement valide. Analyse syntaxique locale PASS; la
  revalidation sur cible reste soumise a autorisation humaine explicite.
- Le document GLAL cite par le plan n'existe pas dans le depot canonique. Aucun
  contenu exploratoire n'a ete invente.
- Le push URL de `origin` est neutralise localement par le protocole invalide
  `relay-required://`; un `git push --dry-run origin` echoue avant le reseau. Le
  fetch GitHub reste disponible. Cette barriere evite le push accidentel mais ne
  revoque pas la cle de deploiement GitHub encore presente; cette action externe
  reste a la charge du proprietaire du depot.

## Sprint 1 - cloture autorisee - 2026-09-08

- O1.6 PASS sur `NRC023496` : la sonde lecture seule a traverse PsExec avec
  l'enveloppe de citation harmonisee. SYSTEM, FullLanguage, IEX, HTTPListener et
  absence de winget sont stables par rapport a la capture precedente. Aucun
  installateur n'a ete invoque.
- Le controle ajoute rapporte GitLabC DNS/TCP443 PASS depuis cette cible.
- O2.1 PASS : fetch reel de GitLabC `main=87b06eb` depuis dispatch-01. Les
  tentatives initiales etaient bloquees par le helper interactif et le chemin
  proxy; le fetch reussit avec helper desactive, PAT uniquement en memoire et
  proxy Git neutralise pour l'appel. Aucun push GitLab.
- O2.2 : ajout du document d'hypothese GLAL transmis; le composant reseau est
  renomme `noeud-relais`, le mot `agent` restant reserve aux agents IA.
- O1.7 : le proprietaire confirme que la cle write reste le canal Codex du miroir
  GitHub. Le push URL local demeure neutralise pour prevenir un push accidentel.
  Sequence imposee : GitLab via relais, confirmation du HEAD canonique, puis
  miroir GitHub sur autorisation. Le critere strict de revocation n'est donc pas
  revendique comme ferme; il est remplace par cette decision humaine explicite.
- Convergence worktrees terminee de facon recuperable. L'ancien HEAD `3a7a051`
  est conserve par `archive/pre-convergence-3a7a051`; les modifications locales,
  dont le brief operateur, sont dans deux stashes nommes `pre-convergence-*`.
  Les ACL interdisaient a Git de remplacer `server.txt`; une copie sans purge a
  donc aligne les fichiers, puis la reference et l'index ont ete pointes vers le
  commit Sprint 1. `C:\TEMP\dispatch` et `C:\TEMP\dispatch-sprint1` avaient le
  meme HEAD et un status propre a la fin du controle.

## Sprint 2 - operateur domaine ds.nrc.ca - 2026-09-08

### Tache 1 - sonde locale NRC023499

- Precondition PASS : hostname `NRC023499`, `PartOfDomain=true`, domaine
  `ds.nrc.ca`. Identite d'execution : compte local `NRC023499\opencode`, pas un
  compte utilisateur DS; cette distinction limite explicitement la conclusion.
- FullLanguage, IEX et HTTPListener PASS. Aucun service/processus CB connu
  detecte, confiance limitee. winget et msstore presents et joignables.
- WinHTTP direct; HKCU ProxyEnable actif sans AutoConfigURL ni ProxyServer.
- Contexte AppX : utilisateur local interactif, pas SYSTEM.
- Comparaison : comportement identique a dispatch-01 pour les capacites
  interactives. La difference winget/msstore avec les anciennes cibles vient du
  contexte SYSTEM observe sur celles-ci, pas d'une preuve d'effet du domaine.

### Tache 2 - runner depuis NRC023499 vers NRC023437

- Premier essai par hostname arrete avant PsExec : partage admin inaccessible
  depuis le compte local. Aucun staging ni commande distante.
- Reprise avec l'entree Credential Manager fournie comme transport transitoire,
  sans conserver son adresse : PASS.
- Sur NRC023437 sous SYSTEM : FullLanguage, IEX, HTTPListener PASS; winget absent;
  GitLabC DNS/TCP443 PASS. Le quoting PsExec et la copie du resultat sont valides.
- Aucun `deploy.txt` ni installateur invoque; une seule cible touchee.

### Tache 3 - GitLabC depuis NRC023499

- DNS et TCP/443 PASS; fetch reel en lecture seule PASS avec PAT uniquement en
  memoire, helper interactif desactive et proxy Git neutralise pour l'appel.
- GitLab `main=94768d40`, commit relais de cloture Sprint 1. Aucun push.
- L'arbre differe du commit local `77e26a5` dans onze fichiers texte par
  normalisation de fins de ligne; le prochain paquet cible `94768d40` comme base.

### Tache 4 - consolidation

- Matrice et comparaison champ par champ ajoutees a
  `docs/CAPABILITY-BASELINES.md`.
- Fixtures non sensibles ajoutees pour la sonde locale et le chemin distant.
- Les observations hors domaine, res.nrc.gc.ca et corp.nrc.gc.ca restent
  inchangees. Aucun commit et aucun push dans cette session.
