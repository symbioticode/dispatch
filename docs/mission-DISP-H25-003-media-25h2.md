# MISSION — DISP-H25-003 — Média 25H2 approuvé : staging, SHA-256 et validation lab

## 0. Métadonnées
Mission ID : DISP-H25-003
Projet : Dispatch — FST Team, NRC-CNRC
Statut : ACTIF (ouverte, non exécutée au-delà du téléchargement décrit ci-dessous)
Dépendance : DISP-H25-001 (console installée), DISP-H25-002 (correctif du Check)
Source de vérité : GitLabC `fst/dispatch` (main). Publication via le canal de relais uniquement.

## 1. Contexte et décision d'artefact

Deux artefacts ont été proposés ; un seul est compatible avec la cible observée :

| Artefact | Fait observé | Verdict |
|---|---|---|
| `Windows.iso` (Bureau) | build **26100.1** (24H2), `install.esd` = Home/Home N/Single Language/Education/Education N/Pro/Pro N — **aucune image Enterprise** | Inadapté |
| ISO 25H2 `…CLIENT_CONSUMER_x64FRE_en-us.iso` | HEAD 200, 7 736 125 440 octets (7,2 Go), build 26200.6584, **consumer**, en-us | Inadapté aux cibles Enterprise ; hors plage ISO du catalogue (22000–26099) |
| **MSU KB5054156** (enablement package) | 170 885 octets, signature `Valid` / `CN=Microsoft Corporation`, source officielle Microsoft | **Retenu** |

Source : `https://catalog.sf.dl.delivery.mp.microsoft.com/filestreamingservice/files/fa84cc49-18b2-4c26-b389-90c96e6ae0d2/public/windows11.0-kb5054156-x64_a0c1638cbcf4cf33dbe9a5bef69db374b4786974.msu`

Preuve locale après téléchargement :
- chemin : `_work\console-web\media\windows11.0-kb5054156-x64_a0c1638cbcf4cf33dbe9a5bef69db374b4786974.msu`
- longueur : 170 885 octets
- **SHA-256 : `92EDDA7EEAA19B60D15CCDF777556BF0662EE9FEA1DCC9AEC281FCF12068044C`**
- Authenticode : `Valid`, signataire Microsoft Corporation

Cible observée en DISP-H25-001 : `NRC-023015`, **Enterprise**, build **26100.6899**, `24H2`. Le prérequis documenté de KB5054156 (KB5064081 / build 26100.5074 ou ultérieur) est donc satisfait par le build observé. La configuration `h25-config.json` associe précisément l'entrée `win11-25h2-ekb` à la plage de builds 26100–26100 : c'est la voie que la console choisira pour cette cible, pas l'ISO.

## 2. Objectifs

- [O1] Copier le MSU téléchargé vers `packages\win11-25h2\enablement-package.msu` (chemin attendu par `h25-config.json`) sans écraser un fichier existant non vérifié.
- [O2] Renseigner **uniquement** le champ `sha256` de l'entrée `win11-25h2-ekb` avec la valeur ci-dessus. Ne pas modifier `win11-25h2-iso`, ne pas déposer l'ISO consumer, ne pas activer `DISPATCH_H25_ALLOW_UPGRADE`.
- [O3] Revérifier après copie : longueur, SHA-256 local == SHA-256 de référence, signature Microsoft valide, ASCII/BOM et AST de tous les scripts inchangés.
- [O4] Rejouer intégralement `scripts\lab-vm\test-h25-console.ps1` (10 contrôles) avec la configuration modifiée, en simulation, sans toucher à une cible.
- [O5] Valider le flux d'upgrade **sur une VM de lab avec snapshot** : Check → dry-run upgrade → état `DRYRUN_OK` ou `BLOCKED` attendu, puis uniquement sur instruction ultérieure un vrai passage. Aucune machine réelle dans cette mission.
- [O6] Préparer le paquet de relais `kbm-outbound\gitlab_commit\h25_media_25h2` : `APPLY.md`, message de commit, `files\`, `SHA256SUMS.txt`. Aucun push direct.

## 3. Procédure

### Partie A — Staging contrôlé
A1. Vérifier l'absence ou l'état de `packages\win11-25h2\enablement-package.msu` avant copie ; ne jamais écraser silencieusement.
A2. Copier depuis `_work\console-web\media\`, recalculer le SHA-256 et la signature.
A3. Modifier `h25-config.json` : champ `sha256` de `win11-25h2-ekb` uniquement. Contrôler que le JSON reste valide et que `deploymentPolicy`/`media` ne changent pas ailleurs.

### Partie B — Tests
B1. Harnais local complet, simulation, port d'essai 18092, domaine DSNRCCA.
B2. Sur VM de lab avec snapshot : Check puis **dry-run** upgrade via l'entrée `win11-25h2-ekb`. Consigner `state`, `blocked`, `method`, `build`, `freeGB`, et l'absence de mutation réelle.
B3. Si le dry-run est `BLOCKED`, documenter la cause exacte ; ne pas la « corriger » en modifiant les seuils.

### Partie C — Publication
C1. Paquet de relais, aucun secret, aucune IP, aucun autre média.
C2. Le fichier `.msu` n'est **pas** versionné ; seul le chemin et le SHA-256 vivent dans `h25-config.json`.

## 4. Interdictions
- Ne pas télécharger ni déposer l'ISO consumer de 7,2 Go.
- Ne pas lancer d'upgrade réel, ne pas activer `DISPATCH_H25_ALLOW_UPGRADE=true`, ne pas faire de reboot.
- Ne pas modifier les autres entrées du catalogue ni les logiques de `h25-console.txt`, `h25-run-remote.txt`, `h25-target.txt`.
- Ne pas contacter de machine réelle ; la VM de lab doit avoir un snapshot avant l'essai.
- Ne pas pousser vers GitLab/GitHub, ne pas écrire d'IP ou de secret dans un fichier.

## 5. Critères de succès
- [ ] MSU présent au chemin attendu, SHA-256 conforme, signature Microsoft valide.
- [ ] `h25-config.json` valide, seul le SHA-256 de l'entrée EKB renseigné.
- [ ] Harnais local 10/10 PASS.
- [ ] Dry-run VM : résultat enregistré, aucune mutation réelle, snapshot intact.
- [ ] Paquet de relais prêt et vérifié.

## 6. Hors périmètre
- Correctif du rapatriement du Check (DISP-H25-002).
- Nettoyage disque et reboot de `NRC-023015` (DISP-H25-004).
- Tout déploiement 25H2 sur une machine réelle.

---
*DISP-H25-003 | FST Team, NRC-CNRC | Décembre 2026 | Mission ouverte ; seul le téléchargement du MSU est effectué.*
