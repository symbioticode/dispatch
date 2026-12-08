# MISSION — DISP-PREP-001 — Integration UI de fstupdate.txt et verification decouplee

## 0. Metadonnees
Mission ID : DISP-PREP-001
Date de creation : 2026-09-11
Auteur / Agent : Claude (revue/architecture) — execution par Codex depuis dispatch-02
Projet : Dispatch — FST Team, NRC-CNRC
Statut : ACTIF
Source de verite : gitlabc.nrc-cnrc.gc.ca/fst/dispatch.git (racine du depot)

## 1. Contexte

`fstupdate.txt` est le script evolutif de preparation post-reimaging (winget, pilotes,
Windows Update, logiciels). Il va continuer a evoluer (ajout d'outils vendor : HP
Image Assistant, Dell Command Update, MS Runtime, etc.) au fil des sessions.

Principe retenu : `fstupdate.txt` **installe/repare**, un second script separe,
`fst-verify.txt`, **confirme** l'etat reel de la machine de facon deterministe et
read-only, independamment de ce que `fstupdate.txt` a rapporte sur lui-meme. C'est le
meme decouplage deja en place ailleurs dans Dispatch (`deploy.txt` installe,
`verify-cisco-remote.txt` verifie separement). La liste des outils vendor a verifier
est declarative (`prep-catalog.json`), pas codee en dur dans `fst-verify.txt` — pour
que l'ajout d'un nouvel outil n'exige pas de modifier la logique du script.

Quatre fichiers sont livres avec cette mission (deja rediges, a copier tels quels
dans le depot, ASCII, testes syntaxiquement) :
- `fst-verify.txt` (racine du depot) — verification read-only
- `prep-catalog.json` (racine du depot) — liste declarative des verifications
- `scripts\lab-vm\run-fst-verify-remote.txt` — lanceur distant, read-only, PsExec
- `scripts\lab-vm\run-fstupdate-remote.txt` — lanceur distant pour fstupdate.txt lui-meme, PsExec

Cette mission ajoute aussi deux nouveaux endpoints/types de job a `server.txt` pour
exposer ces deux scripts dans l'UI Dispatch, sans toucher au catalogue d'applications
existant (`catalog.json` garde son schema msi/exe/msix inchange — la preparation
post-reimaging n'est pas une "app", elle a son propre chemin).

## 2. Objectif general

Rendre `fstupdate.txt` (mutation) et `fst-verify.txt` (confirmation independante)
accessibles depuis l'UI Dispatch, avec un ordre d'integration qui teste d'abord le
chemin sans risque (verification read-only) avant le chemin qui mute une cible reelle.

## 3. Objectifs detailles

- [O1] Copier les quatre fichiers livres dans le depot aux emplacements indiques ci-dessus.
- [O2] Tester `fst-verify.txt` **localement sur dispatch-02** (zero risque — lecture
  seule, jamais de mutation) pour confirmer qu'il parse et produit un JSON valide.
- [O3] Tester `run-fst-verify-remote.txt` contre **NRC052228** (deja prepare,
  etat connu suite a DISP-WINGET-001) — toujours read-only, sert de premiere
  validation du chemin PsExec pour cette nouvelle paire de scripts sans aucun risque
  de mutation.
- [O4] Cabler `server.txt` : ajouter deux nouveaux types de job, `prep-run` et
  `prep-verify`, avec leurs routes et leur section UI (voir Partie A pour le patch
  exact).
- [O5] Ne PAS executer `run-fstupdate-remote.txt` en reel sur une cible sans
  confirmation humaine explicite designant la cible precise — ce script mute
  lourdement une machine (DISM, Windows Update, pilotes) et peut prendre 20-30
  minutes ; ce n'est pas couvert par cette mission, seulement prepare et cable.

## 4. Protocole a observer

### Setup
- Execution depuis dispatch-02, comme pour DISP-WINGET-001.
- `fst-verify.txt` et `run-fst-verify-remote.txt` sont surs a tester des le depart
  (aucune mutation possible) — a faire en premier.
- `run-fstupdate-remote.txt` n'est PAS execute en reel dans cette mission — seulement
  livre, ajoute au depot, et son integration UI cablee ; l'execution reelle attend une
  mission separee avec confirmation explicite de cible.

### Metriques a capter
1. `fst-verify.txt` parse sans erreur (AST) et produit un JSON valide localement.
2. `run-fst-verify-remote.txt` recupere un JSON valide depuis NRC052228, hash verifie.
3. `server.txt` patche parse sans erreur ; les deux nouvelles routes repondent
   correctement en test local (DryRun UI, machine locale uniquement).

## 5. Procedure / Etapes

### Partie A — Patch server.txt (a appliquer, puis valider par AST)

Ajouter ces deux fonctions, sur le meme modele que `Start-JobRun`/`Get-JobStatus`
existantes (reutiliser `Safe-Text`, `$jobRoot`, `$outputRoot`, `$root` deja definis
en tete de `server.txt`) :

```powershell
function Start-PrepVerifyRun {
    param($Body)
    if(-not ($Body.machine -match '^[A-Za-z0-9_.-]{1,64}$')){throw 'Invalid machine.'}
    if($Body.connection -and -not ($Body.connection -match '^([A-Za-z][A-Za-z0-9.-]{1,253}|(?:\d{1,3}\.){3}\d{1,3})$')){throw 'Invalid runtime connection address.'}
    $isLocal = ($Body.machine -ieq 'DRYRUN-LOCAL' -or $Body.machine -ieq $env:COMPUTERNAME)
    $id = [guid]::NewGuid().ToString('N'); $dir = Join-Path $jobRoot $id; New-Item -ItemType Directory -Path $dir -Force | Out-Null
    $log = Join-Path $dir 'job.log'; $mapPath = Join-Path $dir 'job.json'
    if ($isLocal) {
        $command = "`$env:DISPATCH_ROOT='$($root -replace "'","''")';`$env:DISPATCH_PREP_CATALOG='$((Join-Path $root 'prep-catalog.json') -replace "'","''")';Get-Content -LiteralPath '$((Join-Path $root 'fst-verify.txt') -replace "'","''")' -Raw -Encoding ASCII|Invoke-Expression|Set-Content -LiteralPath '$($dir -replace "'","''")\result.json' -Encoding UTF8"
    } else {
        if(-not $env:DISPATCH_PSEXEC_PATH){throw 'DISPATCH_PSEXEC_PATH is required for remote jobs.'}
        $connectionValue = if($Body.connection){$Body.connection}else{$Body.machine}
        $command = "`$env:DISPATCH_ROOT='$($root -replace "'","''")';`$env:DISPATCH_TARGET='$($Body.machine)';`$env:DISPATCH_TARGET_CONNECTION='$($connectionValue -replace "'","''")';`$env:DISPATCH_PSEXEC_PATH='$($env:DISPATCH_PSEXEC_PATH -replace "'","''")';`$env:DISPATCH_PREP_VERIFY_RESULT_DIR='$($dir -replace "'","''")';Get-Content -LiteralPath '$((Join-Path (Join-Path $root 'scripts') 'lab-vm\run-fst-verify-remote.txt') -replace "'","''")' -Raw -Encoding ASCII|Invoke-Expression"
    }
    $map = [ordered]@{jobId=$id;jobType='prep-verify';machine=$Body.machine;isLocal=$isLocal;startedAt=(Get-Date).ToUniversalTime().ToString('o');logPath=$log;dir=$dir}
    $map|ConvertTo-Json -Compress|Set-Content $mapPath -Encoding UTF8
    $p = Start-Process powershell.exe -ArgumentList @('-NoProfile','-NonInteractive','-ExecutionPolicy','Bypass','-Command',$command) -RedirectStandardOutput $log -RedirectStandardError ($log+'.err') -PassThru -WindowStyle Hidden
    $map.pid = $p.Id; $map|ConvertTo-Json -Compress|Set-Content $mapPath -Encoding UTF8
    return [ordered]@{jobId=$id}
}

function Start-PrepRunJob {
    param($Body)
    if(-not ($Body.machine -match '^[A-Za-z0-9_.-]{1,64}$')){throw 'Invalid machine.'}
    if($Body.machine -ieq 'DRYRUN-LOCAL' -or $Body.machine -ieq $env:COMPUTERNAME){throw 'fstupdate.txt must never run against dispatch-01/dispatch-02 -- select a real target.'}
    if($Body.connection -and -not ($Body.connection -match '^([A-Za-z][A-Za-z0-9.-]{1,253}|(?:\d{1,3}\.){3}\d{1,3})$')){throw 'Invalid runtime connection address.'}
    $required = 'PREPARE:{0}' -f $Body.machine
    if($Body.confirmation -cne $required){throw 'Explicit confirmation is missing or does not match. This mutates the target for 20-30 minutes.'}
    if(-not $env:DISPATCH_PSEXEC_PATH){throw 'DISPATCH_PSEXEC_PATH is required.'}
    $id = [guid]::NewGuid().ToString('N'); $dir = Join-Path $jobRoot $id; New-Item -ItemType Directory -Path $dir -Force | Out-Null
    $log = Join-Path $dir 'job.log'; $mapPath = Join-Path $dir 'job.json'
    $connectionValue = if($Body.connection){$Body.connection}else{$Body.machine}
    $command = "`$env:DISPATCH_ROOT='$($root -replace "'","''")';`$env:DISPATCH_TARGET='$($Body.machine)';`$env:DISPATCH_TARGET_CONNECTION='$($connectionValue -replace "'","''")';`$env:DISPATCH_PSEXEC_PATH='$($env:DISPATCH_PSEXEC_PATH -replace "'","''")';`$env:DISPATCH_FSTUPDATE_RESULT_DIR='$($dir -replace "'","''")';Get-Content -LiteralPath '$((Join-Path (Join-Path $root 'scripts') 'lab-vm\run-fstupdate-remote.txt') -replace "'","''")' -Raw -Encoding ASCII|Invoke-Expression"
    $map = [ordered]@{jobId=$id;jobType='prep-run';machine=$Body.machine;startedAt=(Get-Date).ToUniversalTime().ToString('o');logPath=$log;dir=$dir}
    $map|ConvertTo-Json -Compress|Set-Content $mapPath -Encoding UTF8
    $p = Start-Process powershell.exe -ArgumentList @('-NoProfile','-NonInteractive','-ExecutionPolicy','Bypass','-Command',$command) -RedirectStandardOutput $log -RedirectStandardError ($log+'.err') -PassThru -WindowStyle Hidden
    $map.pid = $p.Id; $map|ConvertTo-Json -Compress|Set-Content $mapPath -Encoding UTF8
    return [ordered]@{jobId=$id}
}
```

Ajouter deux routes dans la boucle `while($listener.IsListening)` existante, au meme
niveau que les branches `/deploy` et `/status/`:

```powershell
elseif($c.Request.HttpMethod -eq 'POST' -and $path -eq '/prep/verify'){try{Send-Response $c 202 'application/json; charset=utf-8' ((Start-PrepVerifyRun (Read-Json $c.Request))|ConvertTo-Json -Compress)}catch{Send-Response $c 400 'application/json; charset=utf-8' (([ordered]@{error=$_.Exception.Message})|ConvertTo-Json -Compress)}}
elseif($c.Request.HttpMethod -eq 'POST' -and $path -eq '/prep/run'){try{Send-Response $c 202 'application/json; charset=utf-8' ((Start-PrepRunJob (Read-Json $c.Request))|ConvertTo-Json -Compress)}catch{Send-Response $c 400 'application/json; charset=utf-8' (([ordered]@{error=$_.Exception.Message})|ConvertTo-Json -Compress)}}
```

Etendre `Get-JobStatus` (ou ajouter une branche dediee) pour les types `prep-verify`
et `prep-run` : `prep-verify` est termine avec succes des qu'un fichier `result.json`
(local) ou `fst-verify-*.json` (distant, deja rapatrie par le runner) existe dans
`$map.dir` ; `prep-run` est termine avec succes des qu'un fichier `.html` existe dans
`$map.dir` (rapatrie par `run-fstupdate-remote.txt`). Dans les deux cas, si le
processus (`$map.pid`) n'est plus actif et qu'aucun fichier attendu n'est present
apres un delai raisonnable (10s comme le pattern deja existant pour `remote-deploy`),
l'etat est `failure`.

Ajouter dans `Ui-Page` une section "Preparation post-reimaging" avec deux boutons
distincts (machine + connexion optionnelle, comme le formulaire existant) :
"Verifier l'etat" (POST `/prep/verify`, jamais de confirmation requise, lecture
seule) et "Lancer fstupdate" (POST `/prep/run`, exige la saisie exacte
`PREPARE:<machine>` avant envoi, `prompt()` comme deja fait pour le deploiement reel
d'applications).

### Partie B — Verifications prealables
[B1] `fst-verify.txt`, `run-fst-verify-remote.txt`, `run-fstupdate-remote.txt` et
`server.txt` patche parsent tous sans erreur AST.
[B2] Aucune IP dans les fichiers versionnes ; hostnames canoniques uniquement.
[B3] Confirmer que `Start-PrepRunJob` refuse bien `DRYRUN-LOCAL` et le hostname de
dispatch-02 lui-meme (garde-fou explicite dans le code, a tester).

### Partie C — Execution / Observation
[C1] Localement sur dispatch-02 :
```powershell
$env:DISPATCH_ROOT = (Get-Location).Path
Get-Content .\fst-verify.txt -Raw | Invoke-Expression
```
Attendu : JSON valide, `mutationsPerformed` vide, `winget.functional` refletant l'etat
reel de dispatch-02.

[C2] Contre NRC052228 (deja prepare, read-only, zero risque) :
```powershell
$env:DISPATCH_TARGET = 'NRC052228'
$env:DISPATCH_PSEXEC_PATH = 'C:\ApprovedTools\PsExec64.exe'
Get-Content .\scripts\lab-vm\run-fst-verify-remote.txt -Raw -Encoding ASCII | Invoke-Expression
```
Attendu : JSON rapatrie, `winget.functional=true`, `winget.version=v1.29.290`
(coherent avec le resultat C2 de DISP-WINGET-001).

[C3] Test UI local uniquement (machine = `DRYRUN-LOCAL`, jamais de cible reelle dans
cette mission) : `/prep/verify` repond 202, le job se termine en succes avec un JSON
lisible depuis l'UI.

## 6. Ce que Codex doit faire
1. Copier les quatre fichiers livres aux emplacements indiques (O1).
2. Executer C1 et C2 (read-only uniquement) et rapporter les JSON integralement.
3. Appliquer le patch `server.txt` de la Partie A, valider par AST, puis tester C3
   en local uniquement.
4. Ne PAS executer `run-fstupdate-remote.txt` en reel contre NRC022762, NRC052228, ou
   toute autre machine dans cette mission — livraison et cablage seulement.
5. Journaliser dans `JOURNAL.md`. Commit + push uniquement apres validation complete
   de B1-B3 et C1-C3.

## 7. Criteres de succes
- [ ] Les quatre fichiers sont dans le depot aux bons emplacements, ASCII, parse AST PASS.
- [ ] C1 (local, dispatch-02) : JSON valide, aucune mutation.
- [ ] C2 (NRC052228, read-only) : JSON rapatrie, hash verifie, coherent avec DISP-WINGET-001.
- [ ] `server.txt` patche : parse PASS, `/prep/verify` et `/prep/run` repondent, `Start-PrepRunJob` refuse explicitement dispatch-01/02 comme cible.
- [ ] Aucune execution reelle de `run-fstupdate-remote.txt` dans cette mission.

## 8. Interdictions
- Ne pas executer `run-fstupdate-remote.txt` en reel sur quelque cible que ce soit dans cette mission.
- Ne pas modifier `catalog.json`, `deploy.txt`, ni le schema d'application existant.
- Ne pas inscrire d'adresse IP dans un fichier versionne.
- Ne pas commiter/pusher avant validation complete des criteres de succes.

## 9. Placeholders reutilisables
[DECISION_CRITIQUE] : une fois `run-fstupdate-remote.txt` valide en reel (mission
separee), decider si `prep-run` doit rester manuel (confirmation `PREPARE:<hostname>`)
ou s'integrer a un flux plus automatise pour la fleet post-reimaging.
[KBM_ENTRY] : publier une note KBM+ decrivant le nouveau flux "Preparation
post-reimaging" une fois valide en reel.

## 10. Format attendu
Rapport de mission : `mission-DISP-PREP-001-journal.md`
Livrables :
- `fstupdate.txt` inchange (deja dans le depot)
- `fst-verify.txt`, `prep-catalog.json` (racine du depot)
- `scripts\lab-vm\run-fst-verify-remote.txt`, `scripts\lab-vm\run-fstupdate-remote.txt`
- `server.txt` patche (diff clair)
- JSON de C1 et C2 sous `_work\` (non versionne)
