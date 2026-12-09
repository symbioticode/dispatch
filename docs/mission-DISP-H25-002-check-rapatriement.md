# MISSION — DISP-H25-002 — Correction du rapatriement du Check DISPATCH-25H2

## 0. Métadonnées
Mission ID : DISP-H25-002
Projet : Dispatch — FST Team, NRC-CNRC
Statut : ACTIF
Dépendance : ouverte à la suite de DISP-H25-001 (Check non ingéré par la console)
Source de vérité : GitLabC `fst/dispatch` (main). Publication via le canal de relais uniquement.
Périmètre cible : aucune modification de cible dans cette mission. Une seule cible en lecture seule après accord.

## 1. Contexte observé (DISP-H25-001)

- La console `DISPATCH-25H2` a été installée sur `NRC063774` (poste `ds.nrc.ca`, `FullLanguage`, PowerShell 5.1). Tests locaux : 10/10 PASS.
- Sur l'unique cible pilote `NRC-023015` :
  - **Status réussi** : marqueur `H25_RESULT_JSON=` reçu, JSON rapatrié, hash vérifiable. Retour : `state=REBOOT_PENDING`, `build=26100`, `displayVersion=24H2`, `freeGB=23.8`, `rebootPending=[PendingFileRenameOperations]`.
  - **Check exécuté mais non ingéré** : le script `FST_Triage_Win11_25H2_Readiness_Check.txt` a tourné sous SYSTEM et écrit `C:\Windows\TEMP\FST_TRIAGE_*.json` sur la cible (`verdict=NOT_READY`, `Disk space C:=FAIL 23.8 GB < 40`, `Pending reboot=WARN`, `OS version=WARN 24H2 build 26100.6899`, `mutationsPerformed=[]`). Le runner a pourtant retourné `No result marker returned; PsExec exit 0`. Reproduit deux fois.
  - Le même mécanisme de marqueur fonctionne avec `h25-target.txt` (Status), donc le défaut est isolé au script de triage, pas à PsExec ni au runner en général.
  - Hypothèse non prouvée : les nombreux `Write-Host -ForegroundColor` du triage perturberaient la remontée des `Write-Output` finaux ; à valider par une mesure, pas à affirmer.

## 2. Objectifs

- [O1] Reproduire le défaut en local (simulation + un seul appel lecture seule sur cible désignée) et mesurer précisément ce qui est perdu : sortie stdout du runner, présence du JSON sur la cible,empreinte des deux fichiers.
- [O2] Concevoir le correctif minimal dans une **copie de travail** : ne jamais écrire directement dans le dépôt canonique. Deux voies à comparer : (a) réduire la sortie colorée du triage ; (b) écrire le résultat dans un fichier sur la cible et le rapatrier via le partage admin comme le fait déjà `h25-run-remote.txt` pour `h25-target.txt`.
- [O3] Emballer le correctif dans un paquet de relais `kbm-outbound\gitlab_commit\h25_check_marker_fix` (APPLY.md, message de commit, `files\`, `SHA256SUMS.txt`). Aucun push direct.
- [O4] Rejouer intégralement `scripts\lab-vm\test-h25-console.ps1` (10 contrôles) avec le correctif appliqué en local.
- [O5] Après accord humain explicite, refaire un Check lecture seule sur **une seule** cible et vérifier : marqueur reçu, JSON rapatrié, hash local == hash distant, `host` = hostname attendu, aucune IP dans les journaux.
- [O6] Documenter : entrée OBS-NNN dans `SECURITY_OBSERVATIONS.md` (brouillon), fixture non sensible, entrée `JOURNAL.md`, rapport `mission-DISP-H25-002-journal.md`.

## 3. Procédure

### Partie A — Mesure (lecture seule)
A1. Relire `h25-run-remote.txt` (lignes de staging/payload/lecture du marqueur) et `FST_Triage_Win11_25H2_Readiness_Check.txt` (fin du script, `Write-Output` des marqueurs). Ne rien modifier.
A2. Comparer les deux `job.log` déjà produits : Check (exit 0, marqueur absent) et Status (exit 0, marqueur présent). Conserver les fichiers comme preuve.
A3. Si une nouvelle mesure est nécessaire : une seule cible, une seule action, après confirmation humaine. Toujours positionner explicitement `DISPATCH_TARGET`, `DISPATCH_TARGET_CONNECTION`, `DISPATCH_PSEXEC_PATH`, `DISPATCH_H25_ACTION`, `DISPATCH_H25_RESULT_DIR`.

### Partie B — Correctif en copie de travail
B1. Copier les fichiers à corriger dans `_work\console-web\fix\` ; ne pas éditer `scripts\zone25h2\` avant validation du paquet.
B2. Préférer la voie (b) : fichier de résultat côté cible + lecture via `\\CIBLE\C$`, déjà éprouvée par le runner. Si la voie (a) est retenue, justifier pourquoi la réduction de sortie suffit.
B3. ASCII uniquement, sans BOM, aucune IP, AST 0 erreur. Rejouer le harnais local.

### Partie C — Publication
C1. Paquet `kbm-outbound\gitlab_commit\h25_check_marker_fix` : `APPLY.md`, message de commit, `files\`, `SHA256SUMS.txt`.
C2. Aucun secret, aucun identifiant, aucune IP, aucun média dans le paquet. Aucun push direct vers GitLab ou GitHub.

### Partie D — Vérification réelle (point d'arrêt)
D1. Demander confirmation humaine explicite de la cible avant tout contact.
D2. Un seul Check, puis comparer hash local / hash distant du JSON.
D3. Si échec : documenter, ne pas enchaîner d'actions, ne pas « corriger » le verdict.

## 4. Interdictions
- Ne pas modifier la console, `h25-target.txt`, le catalogue ou la configuration dans cette mission (sauf correctif validé ci-dessus).
- Ne pas exécuter cleanup, upgrade, finalize, reboot, ni déposer de média ou renseigner de SHA-256.
- Ne pas contacter plus d'une cible ni un hôte opérateur.
- Ne pas écrire d'adresse IP, d'identifiant ou de secret dans un fichier, un journal ou un paquet.
- Ne pas affaiblir PsExec, SSH, les ACL, Carbon Black/Trellix ou les GPO.
- Ne pas déclarer le problème résolu sur la seule foi d'un code de sortie PsExec 0.

## 5. Critères de succès
- [ ] Défaut reproduit et mesuré (preuves conservées).
- [ ] Correctif emballé, harnais local 10/10 PASS après rejeu.
- [ ] Paquet de relais prêt et vérifié (hash, AST, ASCII, sans secret/IP).
- [ ] Si D exécutée : Check ingéré par la console, hash local == hash distant, aucune mutation.
- [ ] OBS-NNN, fixture, rapport et entrée `JOURNAL.md` préparés.

## 6. Hors périmètre
- Acquisition du média 25H2 approuvé (mission distincte).
- Nettoyage disque et reboot de `NRC-023015` (autorisation humaine séparée).
- Tout déploiement réel 25H2.

---
*DISP-H25-002 | FST Team, NRC-CNRC | Décembre 2026 | Mission ouverte, non exécutée au-delà de la mesure initiale.*
