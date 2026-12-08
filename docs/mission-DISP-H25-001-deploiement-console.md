# MISSION — DISP-H25-001 — Déploiement initial de la console DISPATCH-25H2 sur un poste opérateur

## 0. Métadonnées
Mission ID : DISP-H25-001
Projet : Dispatch — FST Team, NRC-CNRC
Agent : [AGENT] (Codex / OpenCode) — exécution sur le poste opérateur Windows ci-dessous
Poste opérateur : [NOM_OPERATEUR] (hostname canonique, jamais d'IP)
Palier attendu : [TIER_ATTENDU : legacy-ds.nrc.ca | res | corp | hors-domaine-lab]
Cible pilote (lecture seule uniquement) : [CIBLE_PILOTE ou "aucune"]
Statut : ACTIF
Source de vérité : GitLabC fst/dispatch (main). Publication via le canal de relais uniquement.

## 1. Contexte

**La solution.** `scripts\zone25h2\` est une console web légère (HTTPListener localhost:8081, PowerShell `.txt` chargé via IEX) qui orchestre, depuis un poste opérateur, des actions sur un parc de machines listé dans un classeur (Master Zone 2 Worksheet, 83 machines, domaines CORP / DSNRCCA / RES) :

| Action | Nature | Statut de cette mission |
|---|---|---|
| Check (triage 25H2, `FST_Triage_Win11_25H2_Readiness_Check.txt`) | lecture seule | validable sur une cible pilote |
| Status | lecture seule | validable sur une cible pilote |
| Free disk space (cleanup) | modifie la cible | HORS MISSION (mission séparée, autorisation humaine) |
| Upgrade 25H2 / Finalize | modifie la cible | HORS MISSION (médias non fournis, SHA-256 vides) |

Fichiers livrés avec ce brief : `h25-console.txt`, `h25-run-remote.txt`, `h25-target.txt`, `h25-config.json`, `zone2-machines.csv`, `README.txt`, plus `FST_Triage_Win11_25H2_Readiness_Check.txt` (racine du dépôt). Ils n'ont été testés qu'en simulation (PowerShell 7 sur Linux, `DISPATCH_H25_SIMULATE=true`). Le chemin Windows réel (PsExec, partage admin, SYSTEM) n'est PAS validé : c'est précisément ce que cette mission établit, étape par étape.

**Contraintes d'environnement (identiques au reste de Dispatch).**
- Toute logique PowerShell en `.txt`, chargée par `Get-Content -Raw | Invoke-Expression`. Jamais de `.ps1` à exécuter, jamais de binaire compilé.
- Scripts livrés : ASCII uniquement, sans BOM, testés avant livraison. Hostnames toujours, jamais d'adresse IP dans un fichier versionné, un journal ou un rapport.
- La console exige FullLanguage sur le poste opérateur (HTTPListener = .NET). Les scripts côté cible sont tolérants à CLM.
- PsExec : uniquement la copie Microsoft signée déjà approuvée (`Get-AuthenticodeSignature` = Valid, Microsoft Corporation). Ne jamais en télécharger une autre.
- Variables d'environnement : toujours positionner explicitement `DISPATCH_TARGET` et `DISPATCH_TARGET_CONNECTION` à chaque appel (incident passé : une valeur héritée a visé la mauvaise cible).
- Quoting PsExec : guillemets doubles littéraux autour du payload complet (déjà implémenté dans les runners, ne pas le « simplifier »).
- Stratégie par palier (décision O1.3) : `ds.nrc.ca` et `res.nrc.gc.ca` = préparation après jonction au domaine (nominal) ; `corp.nrc.gc.ca` = étape manuelle préalable, aucune baseline observée ; hors domaine = non validé. Les baselines RES et CORP sont `Pending` : ne rien supposer à leur sujet, observer.
- Dépôt : aucun push direct vers GitLab ou GitHub. Les changements sont déposés dans `kbm-outbound\gitlab_commit\<paquet>` (APPLY.md, message de commit, `files\`, `SHA256SUMS.txt`) et appliqués par le relais FST. Les secrets reçus (ex. `pat.txt`) ne sont jamais journalisés, copiés dans le dépôt, ni inclus dans un paquet ; supprimés après usage.
- Principes : Ground Truth or Silence (distinguer « observé », « déduit », « non testé »), MWE First, One Fact Per Step, Validate Before Automate, Debt Visibility.

## 2. Objectif général

Sur [NOM_OPERATEUR], vérifier l'environnement, y installer la console DISPATCH-25H2 et ses scripts, prouver par des tests croissants qu'elle fonctionne dans CE palier (simulation, puis Check/Status en lecture seule sur au plus la cible pilote), et documenter précisément ce qui marche, ce qui est bloqué et pourquoi. L'agent livre un poste opérateur prêt et un rapport ; il ne lance aucune action modifiant une cible.

## 3. Objectifs détaillés
- [O1] Caractériser le poste opérateur et le palier réel (comparer au [TIER_ATTENDU]) par observation, sans modifier la machine.
- [O2] Décider GO / NOGO d'installation selon la matrice de la section 5.
- [O3] Installer les fichiers, vérifier leur intégrité, aucun secret ni IP sur disque.
- [O4] Tests locaux : syntaxe, harnais de simulation, garde-fous.
- [O5] Validation lecture seule sur la cible pilote (si désignée et GO).
- [O6] Rapport, fixture d'observation, paquet de commit prêt pour le relais, entrée de journal.
- [O7] Laisser un état maintenable : procédure de re-vérification et de mise à jour documentée.

## 4. Protocole d'observation

Métriques à consigner (faits bruts, sans interprétation prématurée) :
1. Hostname, domaine / workgroup, `PartOfDomain`, palier observé vs attendu.
2. Version PowerShell, LanguageMode, identité d'exécution (compte local, compte domaine, SYSTEM).
3. Carbon Black : noms de services/processus connus (confiance limitée si rien trouvé, jamais « absent »).
4. `Get-Content x.txt -Raw | Invoke-Expression` OK ; `System.Net.HttpListener` sur localhost haut port OK ; port 8081 libre.
5. PsExec : chemin, SHA-256, signature, et uniquement si une cible pilote est désignée : TCP/445, accès `\\CIBLE\C$`, résolution DNS (avec et sans tiret, voir README).
6. Proxy/DNS : WinHTTP, PAC, atteignabilité GitLabC DNS + TCP/443 (lecture seule, aucun push).
7. Espace disque du poste opérateur et droits d'écriture sur `_work\`.

## 5. Procédure

### Partie A — Découverte (lecture seule)
A1. Lire le dépôt local : `CLAUDE.md`/`CODEX-BRIEF.md` s'ils existent, `docs\CAPABILITY-BASELINES.md`, `docs\SCOPE-BOUNDARIES.md`, `docs\GIT-GOVERNANCE.md`. Si le dépôt est absent ou sans `.git`, le consigner comme écart (ne pas l'installer sans besoin démontré).
A2. Exécuter la sonde existante : `Get-Content .\scripts\lab-vm\capability-probe.txt -Raw | Invoke-Expression` ; en tirer les métriques 1 à 6. Ne pas modifier la sonde.
A3. Classer le palier observé. Si l'observation contredit [TIER_ATTENDU], le dire et ne pas corriger silencieusement.

### Partie B — Décision GO / NOGO (point d'arrêt si NOGO)

| Constat | Décision |
|---|---|
| LanguageMode du poste opérateur = ConstrainedLanguage, ou HTTPListener bloqué | NOGO console web. Documenter (nouvelle entrée OBS-NNN dans `SECURITY_OBSERVATIONS.md` en brouillon), proposer une alternative (autre poste opérateur), STOP. |
| PsExec approuvé absent ou signature invalide | Installer tout sauf l'exécution distante ; demander la copie signée par le relais (`kbm-outbound`) ; ne pas continuer vers O5. |
| Palier `corp` | Installation locale + simulation seulement (O3, O4). Pas de contact avec des cibles : aucune baseline CORP n'existe. Le consigner comme première observation de ce palier. |
| Palier `res` | Idem CORP tant qu'aucune baseline RES n'a été capturée ; une cible pilote lecture seule n'est permise que sur instruction humaine explicite. |
| Palier `ds.nrc.ca` ou lab, PsExec valide | GO jusqu'à O5. |
| Identité d'exécution = compte local (pas de compte domaine) | Consigner la limite (précédent NRC023499 : l'accès au partage admin a exigé des identifiants transitoires). Ne jamais stocker d'identifiants dans un fichier ; ne pas inventer de contournement. |

### Partie C — Installation
C1. Copier les fichiers livrés dans `<repo>\scripts\zone25h2\` et `FST_Triage_Win11_25H2_Readiness_Check.txt` à la racine ; vérifier `SHA256SUMS.txt` du paquet reçu ; analyse AST : 0 erreur ; contrôle ASCII/BOM ; recherche de motif IPv4 dans tous les fichiers livrés : 0 occurrence.
C2. Vérifier `.gitignore` : `_work/` et `packages/` exclus. Ne pas créer `packages\win11-25h2\` avec des médias (hors mission).
C3. Ne pas modifier `h25-config.json` sauf `operatorHosts` si le hostname de CE poste n'y figure pas (la console ajoute déjà `$env:COMPUTERNAME`). Si une adaptation est nécessaire, la décrire dans le rapport au lieu de réécrire la logique.

### Partie D — Tests locaux (O4)
D1. Écrire `scripts\lab-vm\test-h25-console.ps1` (harnais local uniquement, hors modèle d'exécution cible, comme `test-dispatch-ui.ps1`). Lancer la console avec `DISPATCH_H25_SIMULATE=true`, un port d'essai (18092), `DISPATCH_H25_MACHINES` éventuel, puis vérifier : `/health` (version 0.1.0, simulate=true) ; `/machines` = nombre de lignes du CSV ; un Check sur toutes les machines aboutit sans erreur du serveur, concurrence <= `maxConcurrent` ; un cleanup réel sans confirmation est refusé (`CLEANUP:<n>` exigé) ; un upgrade réel est refusé en simulation ; le poste opérateur et `MIS300SYNVM02` sont ignorés avec raison ; `/export.csv` contient les colonnes Status et Action. Arrêter proprement le processus serveur par son PID (leçon : `Stop-Job` bloque sur HttpListener).
D2. Tout échec : corriger la cause à la source, rejouer, documenter. Pas de contournement dans le harnais.

### Partie E — Validation lecture seule sur cible pilote (O5, seulement si GO et cible désignée)
E1. Point d'arrêt obligatoire : demander la confirmation humaine explicite visant [CIBLE_PILOTE] avant tout contact.
E2. Une seule cible, une seule action à la fois, dans cet ordre : (1) canal : TCP/445 + `\\CIBLE\C$` ; (2) Check via la console ou `h25-run-remote.txt` ; (3) Status. Aucune action cleanup/upgrade/finalize, même en DryRun, sauf instruction humaine ultérieure.
E3. Vérifier le résultat : JSON rapatrié, hash identique côté cible et côté opérateur, `host` = hostname attendu, aucune IP dans les journaux, `mutationsPerformed` vide dans le triage.
E4. Comparer au précédent connu (triage validé sur NRC060187C : verdict ALREADY_25H2, avertissements DISM « repairable » et reboot en attente). Une divergence sur la même machine = observation à documenter, pas à « corriger ».

### Partie F — Clôture
F1. Rapport `mission-DISP-H25-001-journal.md` : tableau observé / déduit / non testé ; décision GO/NOGO motivée ; écarts de dépôt ; commandes exécutées.
F2. Fixture non sensible `fixtures\legacy\<NOM_OPERATEUR>-h25-console-deployment.expected.json` (palier, LanguageMode, résultats des tests, aucune IP, aucun identifiant).
F3. Paquet `kbm-outbound\gitlab_commit\h25_console_deploy` : fichiers de la mission, APPLY.md, message de commit proposé, `SHA256SUMS.txt`. Aucun push direct. Aucun secret.
F4. Entrée dans `JOURNAL.md` (format habituel) avec la prochaine étape claire.

## 6. Ce que l'agent doit faire
1. Exécuter les parties A à F dans l'ordre, un fait à la fois, avec un point d'arrêt avant E.
2. Rapporter chaque sortie de commande qui fonde une conclusion (pas de résumé qui remplace la preuve).
3. Marquer explicitement ce qui n'a pas été testé, notamment : tout chemin d'écriture sur une cible, CORP, RES, Free disk space, Upgrade.
4. S'arrêter et demander dès qu'une décision humaine est requise (cible, identifiants transitoires, installation d'un composant, écart de palier).

## 7. Critères de succès
- [ ] Palier observé documenté et comparé au palier attendu, avec décision GO/NOGO justifiée.
- [ ] Fichiers installés, intégrité vérifiée (hash, AST, ASCII, sans BOM, sans IP).
- [ ] Harnais de simulation PASS, garde-fous confirmés (confirmation, opérateur exclu, upgrade refusé en simulation).
- [ ] Si E exécutée : Check et Status réussis sur la cible pilote unique, hash du JSON identique, aucune mutation.
- [ ] Rapport, fixture et paquet de commit prêts ; rien publié directement.
- [ ] Aucune action cleanup/upgrade/finalize exécutée.

## 8. Interdictions
- Ne pas exécuter Free disk space, Upgrade, Finalize, ni `DISPATCH_H25_ALLOW_UPGRADE=true` ; ne pas renseigner de SHA-256 ni déposer de média.
- Ne pas contacter plus d'une cible, ni une cible non désignée, ni un hôte opérateur (dispatch-01, dispatch-02, ce poste).
- Ne pas inscrire d'adresse IP, d'identifiant, de mot de passe, de PAT ou de contenu de Credential Manager dans un fichier, un journal ou un paquet.
- Ne pas affaiblir SSH, les ACL, Carbon Black, les GPO, ni modifier la politique du poste ; ne pas contourner un blocage de sécurité — le documenter (OBS-NNN) et s'arrêter.
- Ne pas installer d'outil non approuvé (autre que ce qui est listé) ; ne pas télécharger PsExec ; ne pas utiliser impacket/Wine.
- Ne pas pousser vers GitLab/GitHub ; ne pas créer de `.ps1` exécuté sur une cible.
- Ne pas étendre le périmètre (domaines CORP/RES, nouvelles fonctions, refonte) de sa propre initiative.
- Ne pas déclarer un palier « validé » à partir d'une seule machine.

## 9. Rôle de maintien (après la mission)

Cette mission est le déploiement initial. Ensuite l'agent peut être rappelé en support/mainteneur ; il garde alors les mêmes règles :
- Re-vérification : relancer la Partie C1/D sur demande ; un changement d'environnement (mise à jour Windows, politique CB/GPO) se traite comme une régression à caractériser avant tout correctif.
- Évolution : toute modification du code passe par une mission distincte, un paquet de commit via le relais, un harnais rejoué, puis C2 en lecture seule avant tout essai réel.
- Nouvelles capacités (Free disk space, Upgrade, nouveaux paliers) : missions séparées, validées d'abord sur VM avec snapshot, puis sur une seule machine réelle avec confirmation humaine.
- Dette : tout contournement CB/GPO/palier reçoit une entrée OBS-NNN avec son point d'usage dans le code.

## 10. Format attendu
Rapport : `mission-DISP-H25-001-journal.md`
Livrables : fixture JSON, `test-h25-console.ps1`, paquet `h25_console_deploy` (APPLY.md, commit message, files\, SHA256SUMS.txt), entrée `JOURNAL.md`.
À la fin : confirmer le hash du paquet, l'absence de secret/IP, la liste des tests PASS/FAIL, et la prochaine étape proposée (sans l'exécuter).
