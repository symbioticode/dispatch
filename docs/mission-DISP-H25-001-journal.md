# Rapport — mission DISP-H25-001 — Console DISPATCH-25H2 sur poste Legacy

**Date :** 2026-12-08
**Statut :** mission executee jusqu'au dry-run ; parties cleanup/reboot reportees en DISP-H25-004
**Regle appliquee :** Ground Truth or Silence — distinguer observe / deduit / non teste

## 1. Question initiale et reponse

Question : peut-on deployer sans le serveur DISPATCH (indisponible) et lancer la console depuis cette machine Legacy ?

Reponse : **oui pour la console elle-meme**. `h25-console.txt` cree son propre `HttpListener` sur `http://localhost:$port/`, sa propre file de jobs, son etat `_work\h25\state.json`, et lance `h25-run-remote.txt` via `Start-Process powershell.exe ... Get-Content ... | Invoke-Expression`. Aucune reference a `server.txt`, au port 8080 ou a l'API du serveur historique. La panne du serveur DISPATCH n'est pas un blocage. Elle ne supprime pas les dependances : PsExec approuve, partage admin, DNS, port libre, FullLanguage.

## 2. Tableau observe / deduit / non teste

| Fait | Classe | Preuve |
|---|---|---|
| `NRC063774`, `ds.nrc.ca`, `PartOfDomain=True`, PS 5.1.26100.9818, `FullLanguage`, admin | Observe | `Win32_ComputerSystem`, `$PSVersionTable`, `IsInRole(Administrator)` |
| Identite `dsnrcca\admin.andre.dingarea` (compte domaine, pas compte local) | Observe | `whoami` |
| Port 8081 occupe par `macmnsvc.exe` (McAfee Agent) | Observe | PID 7216, `C:\Program Files\McAfee\Agent\` |
| Port 18092 libre, 8081 occupe | Observe | `Get-NetTCPConnection` |
| Scripts livres : ASCII, sans BOM, AST 0 erreur, 0 IPv4 | Observe | harnais `verify-delivery.ps1` |
| PsExec `Valid`, signataire Microsoft Corporation, SHA `8F63A763...1A5BFD` | Observe | `Get-AuthenticodeSignature`, `Get-FileHash` |
| Harnais simulation 10/10 PASS | Observe | `scripts\lab-vm\test-h25-console.ps1` |
| Check/Status/Dry-run sur `NRC-023015` : voir sections 4-6 | Observe | `result.json`, `job.log`, `/machines` |
| Perte du marqueur stdout liee aux nombreux `Write-Host` colores du triage | **Deduit (hypothese)** | Correlation Check vs Status ; mecanisme exact non prouve |
| Le 25H2 peut etre applique comme EKB sur build 26100 sans reinstallation | Deduit de la documentation Microsoft | KB5054156, prerequis KB5064081 satisfait par 26100.6899 |
| Comportement sous CLM, sur RES/CORP, sur d'autres cibles | **Non teste** | aucune capture |
| Upgrade reel, cleanup reel, reboot, finalize | **Non teste** | hors mission / non autorises |

## 3. Decision GO/NOGO (Partie B)

| Constat | Decision |
|---|---|
| `FullLanguage` sur l'operateur | GO console web |
| PsExec approuve signature Microsoft valide | GO jusqu'a O5 |
| Palier `ds.nrc.ca` observe | GO jusqu'a O5 (cible unique designee) |
| Port 8081 occupe | GO sous reserve : port 18092 |
| Identite domaine | limite NRC023499 (compte local) non applicable ici ; acces C$ observe directement |
| Paliers RES/CORP | NOGO : baselines `Pending`, aucune cible contactee |

## 4. Contact cible (une seule cible, une seule action a la fois)

**Cible :** `NRC-023015`, DSNRCCA, domaine `ds.nrc.ca`.
**Canal :** DNS resolu, TCP/445 ouvert, `\\NRC-023015\C$` accessible. Le nom sans tiret ne resolait pas ; `Get-Candidates` essayait sans puis avec tiret, retenait le bon.

### Status (reussi)
```
state=REBOOT_PENDING  build=26100  revision=6899  displayVersion=24H2
freeGB=23.8  rebootPending=[PendingFileRenameOperations]
setupProcesses={}  upgradeTaskPresent=false
H25_RESULT_JSON recu ; hash local == hash distant
```

### Check (d'abord non ingere, puis corrige)
Premier resultat : `psexec_failed`, `No result marker returned; PsExec exit 0`, deux reproductions. Le JSON existait bien sur la cible (`C:\Windows\TEMP\FST_TRIAGE_*.json`) avec `verdict=NOT_READY`, `Disk space C:=FAIL 23.8 GB < 40`, `Pending reboot=WARN`, `OS version=WARN 24H2 build 26100.6899`, `mutationsPerformed=[]`.
Correctif : fallback dans `h25-run-remote.txt` — lire le `FST_TRIAGE_*.json` le plus recent via le partage admin, ecrit dans les 5 secondes precedant l'appel, si le marqueur stdout est absent.
Apres correction :
```
state=done  verdict=NOT_READY  status=Low disk (23.8 GB)  build=26100  freeGB=23.8
local SHA256 = F57EFC1C6358BF9F893468EE0FB567459385B756F148BD80AA08393744D4A149
remote SHA256 = F57EFC1C6358BF9F893468EE0FB567459385B756F148BD80AA08393744D4A149
```

### Upgrade 25H2 — dry-run uniquement
Media : MSU KB5054156, 170 885 octets, SHA `92EDDA7EEAA19B60D15CCDF777556BF0662EE9FEA1DCC9AEC281FCF12068044C`, signature Microsoft.
```
state=BLOCKED
blocked = ["free space 23.8 GB < 40 GB", "reboot pending", "staged media not found"]
dryRun=true ; aucune mutation ; marqueur recu ; hash rapatriable
```
Le troisieme blocage est attendu : le runner ne stage pas le media en dry-run (`H25_NOTE`). Un `DRYRUN_OK` necessite donc aussi un media pré-stage sur la cible.

## 5. Distance au premier deploiement 25H2 reussi dans la console

Portes 1 a 4 : (1) console + tests locaux **franchie** ; (2) Check ingere **franchie apres correctif** ; (3) prerequisites cible (16,2 GB, reboot, media stage) **ouverte** ; (4) mission de deploiement reel avec confirmation **ouverte**.
Au checkpoint final : **2 portes restantes** avant `DRYRUN_OK`, puis une troisieme avant le deploiement reel.

## 6. Ecarts, dette et limites

- McAfee Agent occupe le port par defaut 8081 : nouvelle observation de securite a soumettre (OBS-004).
- Correctif du runner applique en local ; paquet de relais a preparer, aucun push direct.
- `sshd` present mais arrete, sans config ni cle : aucune exposition, aucun tunnel active.
- Changement de reseau declare apres les tests : position `WORKGROUP` annoncee, mais l'observation locale a montré `ds.nrc.ca` au moment du controle ; cible devenue injoignable (DNS plus resolu, TCP/445 ferme). A re-sonder avant toute reprise.
- Aucune action cleanup, upgrade reel, finalize ou reboot executee.

## 7. Livrables
- `scripts\zone25h2\` : console, runners, cible, config (SHA EKB renseigne), CSV, triage a la racine.
- `scripts\lab-vm\test-h25-console.ps1` : harnais local, 10/10 PASS.
- `_work\console-web\` : scripts de verification, de lancement, d'appel, de correction et de nettoyage (pret, non execute).
- `fixtures\legacy\NRC063774-h25-console-deployment.expected.json` : fixture non sensible.
- Missions ouvertes : DISP-H25-002 (correctif Check), 003 (media), 004 (prerequisites cible).
- Paquet de relais : `_work\kbm-outbound\gitlab_commit\h25_console_deploy\` (prepa, non publie).

---
*DISP-H25-001 journal | FST Team, NRC-CNRC | 2026-12-08*
