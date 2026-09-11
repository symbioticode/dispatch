# MISSION — DISP-WINGET-001 — Fiabiliser l'installation winget dans fstupdate.txt (post-reimaging)

## 0. Métadonnées
Mission ID : DISP-WINGET-001
Date de création : 2026-09-08
Auteur / Agent : Claude (revue/architecture) — exécution par Codex sur dispatch-01
Projet : Dispatch — FST Team, NRC-CNRC
Statut : ACTIF
Source de vérité : gitlabc.nrc-cnrc.gc.ca/fst/dispatch.git (`fstupdate.txt`, racine du dépôt)

## 1. Contexte

`fstupdate.txt` (v2.4) est destiné à être le **premier script lancé sur une machine
fraîchement réimagée**, avant tout autre déploiement Dispatch. Sa chaîne actuelle de
réparation winget comporte 3 méthodes (AppX re-registration, PSGallery
`winget-install.ps1` v5.0.6 épinglé, MSIX GitHub direct) mais leur taux de réussite
n'est pas systématique en usage réel.

**Correction de poste d'exécution (2026-09-09) :** cette mission n'utilise PAS
dispatch-01 comme poste d'exécution. dispatch-01 reste hors domaine (WORKGROUP) et
garde son rôle de poste de développement uniquement. La validation DryRun (patch
parse, fonctions extraites, aucune mutation) tourne depuis **dispatch-02**, poste
opérateur intégré au domaine `ds.nrc.ca`.

**Correction du modèle d'exécution réel (2026-09-09) :** contrairement à une version
antérieure de cette mission, l'exécution réelle (C2) n'est PAS locale par un
technicien sur la machine testée. dispatch-01/02/(03) sont des VM de développement et
de test utilisées pour construire le code et établir des baselines d'intégration
progressive — elles ne représentent jamais une cible de déploiement. Les machines de
déploiement réelles sont, sauf justification solide contraire, des **machines
physiques** (NRC022762 et NRC052228 le sont). Le harnais représente l'opérateur NRC
qui se connecte au dashboard Dispatch et provisionne les données de déploiement (tag
name, IP optionnelle, logiciel/paquet/processus) : il est donc invoqué **depuis
dispatch-02 vers la cible via PsExec**, exactement comme le reste du modèle
d'exécution distant de Dispatch (`run-deploy-remote.txt`, `verify-cisco-remote.txt`,
et `fstupdate.txt` lui-même en production selon `README.txt` étape 4 : `PsExec64.exe
\\TARGET -s ...`). Le contexte SYSTEM obtenu via `PsExec -s` n'est pas un biais de
mesure — c'est le contexte réel de production que `fstupdate.txt` gère déjà
explicitement (PATH winget absent sous SYSTEM, etc.).

Séquence de la phase post-reimaging (rappel) : mises à jour Windows, pilotes
matériels, BIOS et jonction au domaine se font AVANT toute session RDP/BeyondTrust
interactive — à ce stade, `PsExec -s` est le seul mécanisme disponible, pas une
alternative parmi d'autres.

**Machines physiques, pas de snapshot :** NRC022762 et NRC052228 sont des machines
physiques. Aucun mécanisme de restauration par snapshot n'existe pour elles (à la
différence d'une VM Proxmox). La procédure de mesure suit donc le précédent déjà
établi pour le pilote Cisco (`verify-cisco-remote.txt`) : capture read-only de l'état
AVANT/APRÈS, sans hypothèse de rollback automatique.

Deux candidats sont identifiés pour l'étape C2 (exécution réelle, hors
dispatch-01/02) :

- **NRC022762** — n'a PAS l'image NRC attendue. Sert uniquement de machine de
  référence pour cette mission (comparaison winget sur image non conforme, pas un
  résultat représentatif du parc). Étudiée séparément (hors périmètre de cette
  mission) comme candidate future poste opérateur/agent sur SRN.
- **NRC052228** — a l'image SRN attendue. C'est la cible réelle de C2 : mesurer
  comment winget s'installe sur cette image AVANT sa jonction au domaine RES (RES =
  SRN), pour comparer contre une image Windows standard une fois jointe.

Ces deux machines ne sont **pas encore jointes à un domaine NRC** au moment de cette
mission (comparable à la position "hors domaine" de baseline 0/1, pas encore
`ds.nrc.ca`/RES). Les adresses IP transmises pour ces deux cibles sont des données
d'exécution transitoires (comme `DISPATCH_TARGET_CONNECTION` ailleurs dans le projet)
et ne doivent jamais apparaître dans le code ou les documents versionnés — seuls les
hostnames canoniques `NRC022762` et `NRC052228` sont utilisés ici.

Observation empirique (Andrei) : la séquence
```powershell
Install-Script -Name winget-install -Force
winget-install -Force
```
(script communautaire `asheroto/winget-install`, publié sur PSGallery) fonctionne de
façon fiable là où les 3 méthodes existantes échouent parfois. `winget_bundle.txt`
documente aussi une voie officielle Microsoft (`Microsoft.WinGet.Client` +
`Repair-WinGetPackageManager -AllUsers`) qui n'est pas encore dans `fstupdate.txt`.

Cette mission recoupe directement l'item **O1.3** de `Dispatch-Plan-Prochains-Sprints.md`
("Chemin winget — trancher plutôt que laisser en suspens") : il faut soit prouver
qu'une installation winget réussit de bout en bout de façon fiable, soit documenter
explicitement pourquoi ce chemin reste dégradé.

Contraintes de sécurité et d'exécution identiques au reste du projet :
- CB-safe : toute logique PS livrée en `.txt`, chargée via `Get-Content -Raw | Invoke-Expression`, jamais en `.ps1` sur une cible.
- CLM : pas d'appel `.NET` statique dans le thread principal ; sous-processus via `Start-Process -ArgumentList` uniquement.
- ASCII only, pas d'em-dash, pas d'emoji dans le code livré.
- `dispatch-01` est un poste de développement hors domaine (WORKGROUP), `dispatch-02` est le poste opérateur intégré à `ds.nrc.ca` — ni l'un ni l'autre n'est une cible de test pour cette mission ; les seules cibles réelles sont NRC022762 et NRC052228 désignées ci-dessus.

Dépendance : cette mission ne modifie que `fstupdate.txt` et son harnais de test
(local sur dispatch-02, distant via `run-winget-method-remote.txt`). Elle ne touche
ni `deploy.txt`, ni `catalog.json`, ni `server.txt`.

## 2. Objectif général

Ajouter la méthode `winget-install` (asheroto, via `Install-Script`) comme **première**
méthode de réparation winget dans `fstupdate.txt`, ajouter
`Repair-WinGetPackageManager -AllUsers` comme méthode de repli immédiatement après, et
valider les deux localement (DryRun, sans toucher de cible NRC) avant tout déploiement
réel. Si la validation confirme un taux de réussite amélioré, préparer la mise à jour
de l'UI (`server.txt` / `catalog.json`) pour exposer cette étape post-reimaging comme
un déploiement distinct.

## 3. Objectifs détaillés

- [O1] Patcher `fstupdate.txt` : nouvelle fonction `Install-WingetViaAssuredScript` (Method 0), insérée avant `Install-WingetViaAppxReregister` dans `Initialize-Winget`.
- [O2] Patcher `fstupdate.txt` : nouvelle fonction `Install-WingetViaWinGetClientModule` (Method 0.5, `Repair-WinGetPackageManager -AllUsers`), tentée uniquement si Method 0 échoue, avant Method 1 (AppX re-register).
- [O3] Renuméroter les logs (`4 methods` -> `5 methods`) et les statuts `$Global:InstallationStatus.Winget.Details` pour refléter la méthode réellement utilisée.
- [O4] Exécuter `test-winget-install-methods.ps1` en DryRun sur **dispatch-02** pour confirmer que les deux nouvelles fonctions s'extraient et se parsent correctement depuis `fstupdate.txt`.
- [O5] Exécuter le harnais en mode réel via `run-winget-method-remote.txt`, depuis
  dispatch-02, avec `PsExec -s` vers chacune des deux cibles physiques désignées
  (jamais en parallèle, jamais sur dispatch-01/02 eux-mêmes) :
  - **NRC022762** (image non conforme, référence uniquement) : `DISPATCH_WINGET_METHOD_DRY_RUN=false` + `DISPATCH_WINGET_METHOD_ALLOW_MUTATION=true`, résultat marqué explicitement `imageStatus=non-conforme-reference-only` dans le rapport.
  - **NRC052228** (image SRN conforme, hors domaine RES pour l'instant) : même mode, résultat marqué `imageStatus=srn-conforme-pre-domain-join`. C'est le résultat qui compte pour la décision O1.3/O1.3bis.
- [O6] Documenter la décision O1.3 dans `Dispatch-Plan-Prochains-Sprints.md` une fois O5 complété sur NRC052228 (succès ou échec, avec preuve). Le résultat NRC022762 est cité comme référence contextuelle, jamais comme preuve principale (image non conforme).
- [O7] Si O5 confirme un taux de réussite fiable sur NRC052228, ouvrir un ticket de suivi (pas dans cette mission) pour exposer `fstupdate.txt` comme étape de déploiement post-reimaging dans l'UI Dispatch (`server.txt` catalogue + bouton dédié).
- [O8] Consigner explicitement, pour NRC052228, l'état AVANT jonction au domaine RES — cette capture ne sera plus reproductible une fois la machine intégrée à RES. Si un second passage post-jonction RES est souhaité, il fait l'objet d'une mission distincte (comparable à O4.1 du Sprint 2 pour dispatch-02).

### ÉTAT DEVIANCE - RESULTATS C2 (2026-09-11)

Suite execution reelle C2 par Codex (rapport F9CA5E52..., JSON EA02EE15...) :

- **NRC052228** : execution realisée (pas DryRun), sous `NT AUTHORITY\SYSTEM`,
  winget absent/`before.functional=false` avant, **Method0 (winget-install
  assured script) réussie**, `after.functional=true`, `after.version=v1.29.290`,
  PsExec/PowerShell exit 0. **DEVIANCE ACCEPTEE** : NRC052228 était jointe a
  `ds.nrc.ca` lors de l'execution => resultat classe
  `imageStatus=srn-conforme-post-domain-join` (et NON pre-domain-join).
  La capture pre-jonction n'est plus reproductible (devi à O8, mission separee).
- **NRC022762** : AUCUNE mutation, aucun JSON. Test de canal : TCP/445
  accessible, mais `IPC$` inaccessible et `C$` -> `Access is denied` avec le
  compte admin `frontline` enregistre dans Credential Manager sous l'IP.
  => Chemin hors domaine non prouvé, pas d'impossibilité technique absolue
  demontree non plus. NRC022762 reste sans test d'execution.
- L'ordre strict initial (NRC022762 puis NRC052228) a été adapté : NRC052228 a
  été executé en premier à la demande explicite d'Andrei (NRC022762 bloquée).
- Conséquence stratégique (validée Andrei) : preparation APRES jonction au
  domaine = chemin nominal (ds.nrc.ca, res.nrc.gc.ca) ; CORP = etape manuelle ;
  hors domaine = non validé/expérimental. Voir section 1.3 du plan.

## 4. Protocole à observer

### Setup
- Répertoire de travail : racine du dépôt `dispatch/` sur **dispatch-02** (poste
  opérateur intégré à `ds.nrc.ca`), avec `$env:DISPATCH_ROOT` positionné si
  l'exécution n'a pas lieu depuis cette racine.
- dispatch-01 prépare/patch le fichier et le transmet via le canal de relais
  habituel ; il n'exécute jamais le harnais, ni en DryRun ni en réel.
- dispatch-02 exécute la validation DryRun localement, et invoque
  `run-winget-method-remote.txt` pour orchestrer l'exécution réelle sur les cibles
  physiques via `PsExec -s` (le mécanisme de production standard, cf.
  `run-deploy-remote.txt` / `verify-cisco-remote.txt`).
- `test-winget-install-methods.ps1` (`scripts\lab-vm\`) tourne sur la machine
  mesurée elle-même : sur dispatch-02 en DryRun, ou sur la cible physique après
  staging via PsExec en exécution réelle — jamais l'inverse.
- NRC022762 et NRC052228 sont des machines physiques : aucun snapshot/rollback
  disponible. La procédure suit le précédent Cisco (capture read-only avant/après).

### Métriques à capter
1. Les 9 fonctions requises (Method 0, 0.5, 1, 2, 3 + dépendances) s'extraient-elles sans erreur de parsing AST depuis `fstupdate.txt` patché ?
2. État winget AVANT/APRÈS sur la machine mesurée (si O5 exécuté) : `functional`, `version`.
3. Quelle méthode a réussi (`Method0`, `Method0.5`, ou repli sur les méthodes 1-3 existantes), ou `allMethodsFailed=true` si les 5 échouent ?
4. Code de sortie PsExec, hash du JSON rapatrié, et tout écart de comportement (proxy, contexte SYSTEM) par rapport au DryRun sur dispatch-02.

## 5. Procédure / Étapes

### Partie A — Préparation
[A1] Appliquer le patch ci-dessous à `fstupdate.txt` (deux nouvelles fonctions + réordonnancement dans `Initialize-Winget`) :

```powershell
function Install-WingetViaAssuredScript {
    Write-Log "Method 0: winget-install (asheroto, PSGallery)..." "INFO"
    $cmd = 'Set-ExecutionPolicy Bypass -Scope Process -Force; try{[Net.WebRequest]::DefaultWebProxy=New-Object Net.WebProxy("http://proxy.paz.nrc.gc.ca:8080/accelerated_pac_base.pac"); [Net.WebRequest]::DefaultWebProxy.Credentials=[Net.CredentialCache]::DefaultNetworkCredentials; [Net.WebRequest]::DefaultWebProxy.BypassProxyOnLocal=$true}catch{}; Unregister-PSRepository PSGallery -ErrorAction SilentlyContinue; Register-PSRepository -Default -ErrorAction SilentlyContinue; Set-PSRepository PSGallery -InstallationPolicy Trusted -ErrorAction SilentlyContinue; try{Install-Script -Name winget-install -Force -Scope CurrentUser -ErrorAction Stop; winget-install -Force; Start-Sleep 5; $null=winget source list 2>$null; exit $LASTEXITCODE}catch{exit 1}'
    if (Invoke-PSCommand -Command $cmd -Description "winget-install (asheroto)") {
        Update-PathFromRegistry
        if (Test-WingetFunctional) { Write-Log "Winget OK via winget-install script" "SUCCESS"; return $true }
    }
    Write-Log "Method 0 failed" "WARNING"; return $false
}

function Install-WingetViaWinGetClientModule {
    Write-Log "Method 0.5: Microsoft.WinGet.Client / Repair-WinGetPackageManager..." "INFO"
    $cmd = 'Set-ExecutionPolicy Bypass -Scope Process -Force; try{Unregister-PSRepository PSGallery -ErrorAction SilentlyContinue; Register-PSRepository -Default -ErrorAction SilentlyContinue; Set-PSRepository PSGallery -InstallationPolicy Trusted -ErrorAction SilentlyContinue; Install-Module -Name Microsoft.WinGet.Client -Repository PSGallery -Force -Scope CurrentUser -ErrorAction Stop; Import-Module Microsoft.WinGet.Client -Force; Repair-WinGetPackageManager -AllUsers -ErrorAction Stop; Start-Sleep 5; $null=winget source list 2>$null; exit $LASTEXITCODE}catch{exit 1}'
    if (Invoke-PSCommand -Command $cmd -Description "Repair-WinGetPackageManager -AllUsers") {
        Update-PathFromRegistry
        if (Test-WingetFunctional) { Write-Log "Winget OK via Repair-WinGetPackageManager" "SUCCESS"; return $true }
    }
    Write-Log "Method 0.5 failed" "WARNING"; return $false
}
```

Dans `Initialize-Winget`, remplacer :
```powershell
    Write-Log "Winget not functional, attempting repair (3 methods)..." "WARNING"

    if (Install-WingetViaAppxReregister) {
```
par :
```powershell
    Write-Log "Winget not functional, attempting repair (5 methods)..." "WARNING"

    if (Install-WingetViaAssuredScript) {
        Repair-WingetSources
        $Global:InstallationStatus.Winget.Status = "Success"
        $Global:InstallationStatus.Winget.Details += "Repaired via winget-install (asheroto)"
        $Global:WingetOk = $true; return
    }
    if (Install-WingetViaWinGetClientModule) {
        Repair-WingetSources
        $Global:InstallationStatus.Winget.Status = "Success"
        $Global:InstallationStatus.Winget.Details += "Repaired via Repair-WinGetPackageManager -AllUsers"
        $Global:WingetOk = $true; return
    }
    if (Install-WingetViaAppxReregister) {
```
(le reste de la chaîne — Method 1 AppX, Method 2 PSGallery script épinglé, Method 3 MSIX GitHub — reste inchangé, en repli final).

[A2] Mettre à jour le message final d'échec `"WINGET: all repair methods exhausted"` si nécessaire pour rester cohérent (pas obligatoire si le texte reste générique).
[A3] Copier `test-winget-install-methods.ps1` dans `scripts\lab-vm\` du dépôt local (hors `.git`, avant commit). Copier également `run-winget-method-remote.txt` dans `scripts\lab-vm\`. Transmettre le `fstupdate.txt` patché et les deux scripts à Codex sur dispatch-02 via le canal de relais habituel — dispatch-01 ne fait que préparer et transmettre, jamais exécuter cette étape.

### Partie B — Vérifications préalables
[B1] `Get-Content .\fstupdate.txt -Raw | Out-Null` (ou parse AST) pour confirmer l'absence d'erreur de syntaxe après patch.
[B2] Confirmer qu'aucune IP n'a été introduite (règle "hostnames toujours, jamais les IPs") — le proxy reste `proxy.paz.nrc.gc.ca`, déjà utilisé ailleurs dans le fichier ; toute adresse IP de cible reste une variable d'exécution transitoire (`DISPATCH_TARGET_CONNECTION`), jamais écrite dans un fichier versionné.
[B3] Confirmer que `PsExec64.exe` utilisé est bien la copie signée Microsoft déjà validée (`Get-AuthenticodeSignature`, cf. précédent baseline 1) — ne pas en télécharger une nouvelle copie.

### Partie C — Exécution / Observation
[C1] Exécuter en DryRun (par défaut), depuis dispatch-02 :
```powershell
$env:DISPATCH_ROOT = (Get-Location).Path
Get-Content .\scripts\lab-vm\test-winget-install-methods.ps1 -Raw | Invoke-Expression
```
Attendu : `WINGET_METHOD_TEST_DRY_RUN=True`, les 9 fonctions requises trouvées (`functionsFound` tout à `true`), aucune mutation.

[C2] Sur chacune des deux cibles désignées (NRC022762 puis NRC052228, jamais en
parallèle sur la même fenêtre de test pour ne pas mélanger les journaux), depuis
dispatch-02, via `run-winget-method-remote.txt` (staging + `PsExec -s`, le même
mécanisme que `run-deploy-remote.txt`/`verify-cisco-remote.txt`) :
```powershell
$env:DISPATCH_ROOT = (Get-Location).Path
$env:DISPATCH_TARGET = 'NRC022762'   # puis 'NRC052228' au passage suivant
$env:DISPATCH_PSEXEC_PATH = 'C:\ApprovedTools\PsExec64.exe'
$env:DISPATCH_TARGET_CONNECTION = ''  # adresse IP transitoire uniquement si le hostname ne se résout pas
$env:DISPATCH_WINGET_METHOD_DRY_RUN = 'false'
$env:DISPATCH_WINGET_METHOD_ALLOW_MUTATION = 'true'
Get-Content .\scripts\lab-vm\run-winget-method-remote.txt -Raw -Encoding ASCII | Invoke-Expression
```
Machines physiques : aucun snapshot disponible. Capturer l'état AVANT/APRÈS via le
JSON produit (avant/après winget déjà inclus dans le résultat du harnais) ; ne pas
supposer de rollback possible. Rapatrier le JSON sous
`_work\winget-method-remote\<hostname>\` vers dispatch-01 pour archivage dans le
rapport de mission (le JSON lui-même reste sous `_work`, non versionné ; seule une
synthèse va dans `fixtures\` si une décision versionnable en découle, comme pour les
baselines existantes). Vérifier le hash du JSON rapatrié contre celui produit sur la
cible, comme pour le cycle DryRun précédent.

## 6. Ce que Codex doit faire
1. Appliquer le patch de la Partie A à `fstupdate.txt` exactement comme spécifié, sans modifier le reste du fichier (préparé et transmis par OpenCode depuis dispatch-01, appliqué/vérifié sur dispatch-02).
2. Ajouter `test-winget-install-methods.ps1` et `run-winget-method-remote.txt` sous `scripts\lab-vm\` sur dispatch-02.
3. Exécuter la Partie B et C1 (DryRun) **sur dispatch-02** et rapporter le JSON produit intégralement.
4. Exécuter C2 uniquement sur confirmation humaine explicite, dans l'ordre NRC022762 puis NRC052228, via `run-winget-method-remote.txt` depuis dispatch-02 — jamais localement sur dispatch-01/02, jamais sur une autre cible que ces deux hostnames désignés.
5. Journaliser le résultat dans `JOURNAL.md` selon le format habituel du projet.
6. `git commit` + `deploy.ps1` uniquement après C1 validé (PASS), jamais avant.

## 7. Critères de succès
- [x] `fstupdate.txt` patché, ASCII-only, parse sans erreur.
- [x] `test-winget-install-methods.ps1` et `run-winget-method-remote.txt` livrés sous `scripts\lab-vm\` sur dispatch-02, DryRun par défaut.
- [x] Exécution DryRun (C1) **sur dispatch-02** : PASS, `functionsFound` tout à `true` (9 fonctions), JSON produit sous `_work\winget-method-dryrun\`.
- [x] Aucune commande de cette mission n'a mutée dispatch-01 ou dispatch-02.
- [~] C2 exécuté via `PsExec -s` depuis dispatch-02 — DEVIANCE ACTEE : seul `NRC052228` exécuté (post-domain-join, ordre adapté à la demande d'Andrei) ; `NRC022762` NON exécuté (échec canal SMB admin, IPC$/C$ refusés). JSON hash vérifié pour NRC052228.
- [~] Résultat NRC052228 documenté et reporté vers la décision O1.3 dans `Dispatch-Plan-Prochains-Sprints.md` (evidence post-jonction acceptée + deviance actée) ; résultat NRC022762 cité en contexte seulement.
- [x] Aucune IP n'apparaît dans le rapport de mission versionné ni dans `JOURNAL.md` — seuls les hostnames `NRC022762` et `NRC052228` sont utilisés.

## 8. Interdictions
- [x] Ne pas exécuter la chaîne réelle (`DISPATCH_WINGET_METHOD_DRY_RUN=false`) localement sur dispatch-01 ou dispatch-02 — respecté, exécution distante uniquement.
- [~] Ne pas joindre `NRC052228` au domaine RES avant C2 — DEVIANCE ACTEE : NRC052228 était jointe a `ds.nrc.ca` lors de l'execution ; capture pre-jonction n'est plus reproductible (reportee a O8, mission separee).
- Ne pas traiter le résultat NRC022762 comme représentatif du parc NRC standard — image non conforme, référence contextuelle uniquement ; ne pas l'utiliser seul pour trancher O1.3.
- Ne pas engager la piste "NRC022762 comme poste opérateur/agent SRN" dans cette mission — explicitement hors périmètre, à traiter séparément une fois la question d'image résolue.
- Ne pas modifier `deploy.txt`, `catalog.json` ou `server.txt` dans cette mission — la mise à jour UI (O7) est un ticket de suivi séparé, conditionné à un résultat C2 positif sur NRC052228.
- Ne pas pousser directement vers GitHub — canal de relais documenté uniquement (cf. O1.7 du plan de sprint).
- Ne pas inscrire d'adresse IP dans `fstupdate.txt`, les harnais, le rapport de mission ou `JOURNAL.md` — hostnames canoniques uniquement ; les IPs restent des données d'exécution transitoires (`DISPATCH_TARGET_CONNECTION`) hors document versionné.
- Ne pas supposer un mécanisme de rollback/snapshot sur NRC022762 ou NRC052228 — ce sont des machines physiques ; procéder par capture read-only avant/après comme pour le pilote Cisco.

## 9. Placeholders réutilisables
[DECISION_CRITIQUE] : le taux de réussite mesuré en C2 tranche l'item O1.3 (chemin winget conservé vs déprioritisé) — reporter cette décision explicitement dans `Dispatch-Plan-Prochains-Sprints.md`, section 1.3.
[KBM_ENTRY] : si validé, publier une courte note KBM+ décrivant la nouvelle méthode 0/0.5, pour que les autres techniciens sachent que `fstupdate.txt` a changé.
[LOG_ENTRY] : entrée `JOURNAL.md` datée, format existant (## YYYY-MM-DD — Session N : titre).

## 10. Format attendu
Rapport de mission : `mission-DISP-WINGET-001-journal.md`
Livrables :
- `fstupdate.txt` patché (diff clair contre la version actuelle)
- `scripts\lab-vm\test-winget-install-methods.ps1`
- `scripts\lab-vm\run-winget-method-remote.txt`
- JSON de résultat DryRun (dispatch-02) et réel (NRC022762, NRC052228) sous `_work\` (non versionné, gitignored comme le reste de `_work\`)
- Mise à jour de `Dispatch-Plan-Prochains-Sprints.md` section 1.3 (une fois C2 exécuté sur NRC052228)
