# MISSION — DISP-H25-004 — Prérequis de `NRC-023015` : espace disque et reboot

## 0. Métadonnées
Mission ID : DISP-H25-004
Projet : Dispatch — FST Team, NRC-CNRC
Statut : ACTIF (ouverte, **aucune action d'exécution autorisée à ce stade**)
Dépendance : DISP-H25-001 (observation), DISP-H25-002 (Check fiable), DISP-H25-003 (média qualifié)
Source de vérité : GitLabC `fst/dispatch` (main). Publication via le canal de relais uniquement.

## 1. Contexte observé (DISP-H25-001, lecture seule)

Sur l'unique cible pilote désignée `NRC-023015` (DSNRCCA, domaine `ds.nrc.ca`) :

- **Status réussi** via la console : `state=REBOOT_PENDING`, `build=26100`, `revision=6899`, `displayVersion=24H2`, `freeGB=23.8`, `rebootPending=[PendingFileRenameOperations]`, `setupProcesses={}`, `upgradeTaskPresent=false`.
- **Check réel** (triage sous SYSTEM, JSON écrit sur la cible mais non rapatrié par le runner) : `verdict=NOT_READY`, `Disk space C:=FAIL « 23.8 GB free of 237.5 GB (minimum 40 GB) »`, `Pending reboot=WARN`, `OS version=WARN « 24H2 build 26100.6899 »`, `mutationsPerformed=[]`.
- Écart à combler : **16,2 GB** minimum sur C: (23,8 → 40), plus un **redémarrage** pour lever `PendingFileRenameOperations`.

Ces deux actions étaient explicitement **hors périmètre de DISP-H25-001** ; elles font l'objet de cette mission séparée, conformément à l'autorisation donnée.

## 2. Objectifs

- [O1] Revalider l'état de la cible en lecture seule avant toute modification (espace libre, reboot en attente, absence de processus de setup, identité d'exécution).
- [O2] Nettoyage de l'espace disque : uniquement les catégories autorisées par `h25-target.txt` action `cleanup` (cache DO, cache de téléchargement Windows Update, `Windows\Temp` > 7 jours, component cleanup). Aucune suppression hors de ces catégories.
- [O3] Redémarrage : **jamais automatique**. Doit être demandé et confirmé par un humain, avec le bon contexte utilisateur ; la console n'effectue pas de reboot (setup `/noreboot`, EKB `/NoRestart`).
- [O4] Après reboot, rejouer Check et Status en lecture seule et consigner l'évolution réelle des faits. Ne pas interpréter un `READY` comme une autorisation d'upgrade.
- [O5] Documenter : rapport, prérequis avant/après, toute OBS-NNN liée à une contrainte rencontrée, entrée `JOURNAL.md`.

## 3. Procédure

### Partie A — Revalidation (lecture seule)
A1. Confirmer le hostname canonique et la position domaine ; jamais d'adresse IP dans un fichier ou un journal.
A2. Sonde de capacité / Status : espace libre C:, reboot en attente, processus de setup, tâche d'upgrade. Conserver les sorties brutes.
A3. Si l'état diffère de DISP-H25-001, s'arrêter et le signaler avant toute modification.

### Partie B — Point d'arrêt humain (obligatoire)
B1. Demander confirmation explicite pour **l'action exacte** (cleanup ou reboot), la cible unique `NRC-023015` et le fenêtre d'exécution. Aucune confirmation générique.
B2. Toujours positionner explicitement `DISPATCH_TARGET`, `DISPATCH_TARGET_CONNECTION`, `DISPATCH_PSEXEC_PATH`, `DISPATCH_H25_ACTION`, `DISPATCH_H25_RESULT_DIR` à chaque appel.
B3. Le nettoyage réel via la console exige la confirmation littérale `CLEANUP:1` ; ne la saisir qu'après B1.

### Partie C — Exécution (une seule action à la fois)
C1. Nettoyage uniquement : une action, une cible, résultat JSON rapatrié, hash local == hash distant, `mutationsPerformed` documenté selon le contrat de l'outil.
C2. Vérifier l'espace libre après nettoyage. Si l'objectif de 40 GB n'est pas atteint, s'arrêter et demander une décision ; ne pas élargir les catégories de suppression.
C3. Reboot : seulement après une nouvelle confirmation humaine explicite, avec information de l'utilisateur de la machine. Aucun `shutdown` lancé depuis un contexte SYSTEM sans accord.

### Partie D — Après reboot
D1. Check + Status en lecture seule ; comparer aux valeurs de la Partie A.
D2. Consigner ce qui a changé et ce qui reste bloqué, sans proposer d'upgrade dans cette mission.

## 4. Interdictions
- Ne pas exécuter Upgrade, Finalize, ni activer `DISPATCH_H25_ALLOW_UPGRADE=true`.
- Ne pas déposer de média ni renseigner de SHA-256 (voir DISP-H25-003).
- Ne supprimer aucune catégorie de fichiers hors de celles déclarées par l'action `cleanup` validée.
- Ne pas contacter une autre cible ni un hôte opérateur.
- Ne pas écrire d'adresse IP, d'identifiant, de mot de passe ou de secret dans un fichier, un journal ou un paquet.
- Ne pas contourner un blocage de sécurité : le documenter (OBS-NNN) et s'arrêter.

## 5. Critères de succès
- [ ] État avant/après documenté avec sorties brutes.
- [ ] Nettoyage limité aux catégories autorisées, espace libre mesuré, hash du JSON conforme.
- [ ] Reboot effectué uniquement sur confirmation humaine explicite et avec l'utilisateur informé.
- [ ] Check et Status rejoués en lecture seule après reboot ; faits comparés sans interprétation abusive.
- [ ] Rapport, fixture non sensible et entrée `JOURNAL.md` préparés ; aucun push direct.

## 6. Hors périmètre
- Correction du rapatriement du Check (DISP-H25-002), média 25H2 (DISP-H25-003), et tout déploiement réel 25H2 (mission ultérieure distincte).

---
*DISP-H25-004 | FST Team, NRC-CNRC | Décembre 2026 | Mission ouverte ; aucune action sur la cible autorisée à ce stade.*
