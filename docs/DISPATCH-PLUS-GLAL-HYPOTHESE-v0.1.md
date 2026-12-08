# Dispatch+ — Hypothèse GLAL (branche exploratoire)

**FST Team — NRC-CNRC**
Version 0.1 | Septembre 2026 | Statut : hypothèse non validée, ne remplace pas la roadmap Dispatch actuelle

---

## 0. Positionnement de ce document

**Ceci n'est pas une nouvelle roadmap.** La roadmap Dispatch (Phases 0-5, `DISPATCH-PHASES.md`) reste le chemin principal et le seul actuellement engagé en production (pilote Cisco NRC023437/NRC023496 validé). Ce document décrit une **branche hypothèse** — une piste architecturale pour adresser un problème de coordination anticipé (Phase 3+), pas encore rencontré en conditions réelles.

Trois raisons de la traiter explicitement comme hypothèse et non comme plan :

1. **gittuf est un protocole récent (2025).** Aucun historique de production à grande échelle, aucune expérience interne NRC avec cet outil. Le risque n'est pas seulement technique — c'est aussi un risque de maintenabilité à moyen terme si le projet gittuf ralentit ou change de direction.
2. **Les contraintes Windows (CB, CLM, GPO, proxy par palier) sont la cause d'échec n°1 documentée dans ce projet.** Baseline 1 a déjà montré une différence de configuration proxy entre deux machines du *même* palier Legacy. Ajouter une couche de coordination cross-réseau avant d'avoir fini de caractériser ces différences serait construire sur du sable.
3. **Les baselines de sécurité de domaine ne sont pas terminées.** Seuls les paliers 0 (hors domaine) et 1 (Legacy, 2 cibles) sont documentés. Les paliers `res.nrc.gc.ca` et `corp.nrc.gc.ca` — précisément les réseaux que cette hypothèse voudrait relier — sont encore `Pending` dans `CAPABILITY-BASELINES.md`.

**Règle de gouvernance pour cette branche :** aucun changement d'architecture réel sur Dispatch tant que cette hypothèse n'a pas franchi son propre GO/NOGO (section 4). Le travail sur cette branche se fait **en parallèle**, sans bloquer ni redéfinir les phases 2-5 en cours.

---

## 1. Le problème que cette hypothèse cherche à résoudre

Le projet initial suppose un poste opérateur Dispatch par réseau, avec un technicien connecté en RDP dessus, authentifié, qui ouvre localement la page Web Dispatch et saisit ses paramètres (machine cible, application). Le poste opérateur est donc **actif et local** : l'input humain et l'exécution PsExec ont lieu sur la même machine, sans traversée de frontière réseau.

À l'échelle de 4 réseaux NRC isolés et ~50 techniciens partageant potentiellement 4 postes, ce modèle pose un problème de coordination pure (contention d'accès, maintenance x4, pas de vue d'ensemble) — pas un problème technique de Dispatch lui-même.

L'hypothèse Dispatch+ propose une UI web centrale unique, qui ne s'exécute sur aucun des 4 réseaux isolés, et qui **route la décision d'installation** (pas le paquet binaire — celui-ci reste géré par le staging local existant, option B) vers le poste opérateur du réseau concerné.

Cela change la nature du poste opérateur : il passe de **actif/local** à **passif/isolé** — il ne peut plus être contacté directement depuis l'UI centrale (c'est justement pour ça qu'il existe : il détient le seul accès légitime à son réseau). Il doit donc récupérer ses instructions par un canal qu'il initie lui-même.

C'est ce problème précis — agent passif derrière une frontière, canal de contrôle en pull uniquement — que le protocole GLAL (Git-Ledger Agent Link) a été conçu pour adresser.

---

## 2. Ce que GLAL apporterait, à valider

| Élément GLAL | Rôle dans Dispatch+ | Statut |
|---|---|---|
| `refs/status/agent-<id>` par agent | Un ref par réseau NRC (`agent-legacy`, `agent-res`, `agent-corp`, `agent-hors-domaine`) plutôt que par technicien | Hypothèse — mapping naturel mais non testé |
| GitLabC comme canal d'émission | Réutilise la source de vérité déjà en place, pas de forge cloud nouveau | Cohérent avec la règle existante « GitLab est la source de vérité » |
| Enveloppe signée (COSE_Sign1/Ed25519) | Remplace la confirmation `DEPLOY:<hostname>:<appId>` actuelle, tapée en local, par une confirmation vérifiable à travers un canal découplé dans le temps et l'espace | Nécessaire *si* la confirmation transite par un relais — sinon surdimensionné |
| gittuf RSL (Reference State Log) | Historique immuable et vérifiable indépendamment du forge — détecte une falsification même en cas de compromission de GitLabC | Le plus incertain : outillage jeune, pas d'expérience interne |
| Détection de convergence multi-agent | Recoupe le Prusik Principle déjà documenté dans le D-SIG Dispatch (`CRITICAL_FALL` simultané = signal de policy, pas d'incident isolé) | Conceptuellement déjà aligné, indépendant de gittuf |

**Point de bascule du jugement par rapport à l'analyse précédente :** dans le modèle poste-par-technicien, la confirmation de déploiement était colocalisée avec l'exécution — pas de fossé de confiance à combler. Dans le modèle centralisé, l'UI, la décision et l'exécution sont sur trois machines différentes, potentiellement à des instants différents. C'est ce fossé qui justifie (ou non) le poids cryptographique de GLAL — à condition que le canal de transport (GitLabC) soit lui-même joignable de façon fiable depuis les 4 paliers, ce qui reste à prouver.

---

## 3. Ce qui reste ouvert (pas des faiblesses tranchées — des inconnues)

1. **Reachabilité de GitLabC depuis les 4 paliers.** Baseline 1 a déjà montré une divergence de configuration proxy entre deux machines du même palier Legacy. Rien ne garantit que `git fetch`/`git push` vers GitLabC soit uniformément possible depuis res.nrc.gc.ca et corp.nrc.gc.ca. C'est un préalable, pas un détail.
2. **Latence de polling vs UX de logs en direct.** Le `server.txt` actuel fait du polling HTTP à ~250ms avec logs affichés en direct dans le navigateur. Un modèle de relais par commits Git introduit un délai structurel. À concevoir : soit un intervalle de poll court côté poste opérateur, soit garder un canal secondaire réactif (webhook GitLab, ou HTTP direct une fois le job pris en charge) pour l'affichage en direct, en ne faisant transiter par GLAL que la décision/autorisation initiale.
3. **Poids opérationnel de gittuf.** Gestion de clés, rotation, procédure de révocation — tout cela devient une nouvelle surface à maintenir, alors que la maintenance croissante est précisément le problème que Dispatch+ cherche à réduire. Une alternative allégée (commits Git signés GPG + branches protégées / CODEOWNERS sur GitLabC) mérite d'être évaluée en parallèle comme version « GLAL minimal » avant d'investir dans l'appareil complet.
4. **Terminologie « agent » à ne pas confondre.** Dans GLAL, « agent » désigne le nœud d'exécution sur le réseau isolé (ici : le poste opérateur). Dans Dispatch, « agent » désigne déjà Codex/OpenCode/Claude dans l'architecture IA documentée dans les mémoires du projet. Ces deux usages ne se recouvrent pas et doivent être nommés différemment dans toute documentation ultérieure pour éviter une confusion coûteuse (ex. « nœud-relais » ou « agent-réseau » pour GLAL, réservant « agent » à l'architecture IA).

---

## 4. Critères GO/NOGO pour cette branche hypothèse

Avant tout changement d'architecture réel sur Dispatch :

- [ ] **Baseline GitLabC-reachability** (nouvelle baseline, en parallèle des baselines 0/1 existantes) : `git fetch`/`git push` testé depuis un poste opérateur sur chacun des 4 paliers, proxy/DNS documentés par palier comme pour `CAPABILITY-BASELINES.md`.
- [ ] Confirmation que les paliers `res.nrc.gc.ca` et `corp.nrc.gc.ca` (actuellement `Pending`) ont au moins atteint le même niveau d'observation que la baseline 1 Legacy.
- [ ] Maquette de latence : mesure du délai réel poll→exécution sur un cycle GLAL simplifié (sans gittuf, commit Git simple), comparé au seuil UX acceptable pour un technicien qui attend un retour.
- [ ] Décision explicite : gittuf complet, ou version allégée (commits signés + policy CODEOWNERS) — à trancher seulement après le point précédent, pas avant.
- [ ] Renommage de « agent » côté GLAL pour éviter la collision avec l'architecture IA Dispatch (Codex/OpenCode/Claude).

**Tant que ces points ne sont pas levés, aucune des phases Dispatch 2-5 en cours n'est modifiée par cette hypothèse.** Le travail de baseline peut démarrer immédiatement, en parallèle, sans dépendance bloquante sur les livrables actuels (Cisco/Entrust, extension aux paliers res/corp pour Dispatch lui-même).

---

## 5. Question subsidiaire — les opérateurs doivent-ils être Windows, et les « agents » des LLM ?

### Les postes opérateurs doivent-ils être Windows ?

**Non, pas structurellement — mais une contrainte technique précise limite le choix, pas une contrainte de principe.**

Le rôle du poste opérateur dans Dispatch+ (comme dans Dispatch actuel) est : héberger l'UI/le relais, détenir l'accès réseau au palier isolé, et **invoquer PsExec64.exe** vers les cibles Windows. Rien dans ce rôle n'exige que le poste opérateur lui-même tourne Windows :

- Le CB-safe / CLM ne s'applique **qu'aux cibles** (endpoints NRC managés), jamais au poste opérateur. C'est une confusion que j'ai faite dans une analyse précédente et qu'il faut corriger : le poste opérateur n'est pas sous Carbon Black.
- Un précédent existe déjà dans le projet : **netpulse-vm est un nœud Ubuntu/NixOS** qui héberge le repo Dispatch et fait tourner Codex/git — c'est-à-dire qu'un rôle « opérateur » Linux existe déjà dans l'architecture, juste pas encore pour l'exécution PsExec elle-même.
- Un agent de polling GLAL (git, curl, vérification de signature) n'a besoin de rien de spécifiquement Windows.

**La vraie limite technique** : `PsExec64.exe` est un binaire Windows, Sysinternals, explicitement autorisé par NRC IT (documenté dans `FST_Remote_App_Deployment_Procedure_v1.0.docx`, section 2). Deux voies possibles pour un nœud NixOS :

1. **Wine/émulation** pour exécuter `PsExec64.exe` tel quel — techniquement possible mais fragile, et change la nature de l'exécutable réellement lancé (perte de la garantie « c'est le binaire signé Microsoft qu'on connaît »).
2. **Réimplémentation native Linux du protocole SMB/RPC** (ex. via `impacket`, qui fournit un équivalent psexec) — techniquement mature, mais c'est **un outil différent**, pas `PsExec64.exe`. Cela sort du périmètre « outils approuvés » documenté et nécessiterait une **nouvelle autorisation NRC IT / CyberDefence**, pas juste une validation technique. C'est un changement de posture de sécurité, pas un détail d'implémentation.

**Conclusion sur ce point : héberger l'opérateur (UI, relais GLAL, staging de paquets) sur NixOS est plausible et cohérent avec l'existant (netpulse-vm). Faire exécuter l'action PsExec elle-même depuis ce nœud est la partie qui reste à trancher — et c'est une décision d'autorisation avant d'être une décision technique.** Une architecture hybride est envisageable : opérateur NixOS pour l'UI/relais/GLAL, avec un sous-composant minimal Windows (VM légère ou conteneur Windows) dédié uniquement à l'appel `PsExec64.exe`, gardant ainsi l'outil approuvé intact.

### Les « agents » doivent-ils être des LLM ?

**Non — et c'est une confusion terminologique à lever, pas une question de conception.** Dans le vocabulaire GLAL, « agent » = le nœud d'exécution sur le réseau isolé (le poste opérateur lui-même, ou le processus de polling qu'il fait tourner). Ce n'est **pas** un agent au sens IA. Rien dans le protocole GLAL n'implique ni ne bénéficie d'un LLM à cet endroit : le cycle pull → vérification signature → exécution whitelistée → signature du statut → push est un pipeline déterministe, sans décision à base de modèle de langage.

L'architecture IA de Dispatch (Codex : génération/exécution ; OpenCode : documentation/KBM+ ; Claude : revue/architecture) reste un rôle **en amont**, sur le repo et le développement de Dispatch — pas dans la boucle d'exécution GLAL elle-même. Les deux architectures (agents IA du projet, agents-réseau GLAL) coexistent sans se substituer l'une à l'autre, mais partager le mot « agent » entre elles est une source de confusion à corriger dans la documentation dès que cette branche progresse (cf. section 3, point 4).

---

*DISPATCH-PLUS-GLAL-HYPOTHESE-v0.1 | FST Team | NRC-CNRC | Septembre 2026 | Branche exploratoire, non intégrée à la roadmap principale*
