# DISPATCH — Plan d'implementation, prochains sprints

**FST Team, NRC-CNRC | Document interne | Septembre 2026**
*Post-revue methodologique*

---

## 0. Note methodologique

Les cinq premieres phases ont ete pilotees par une succession de prompts reactifs : chaque session repondait a ce que la precedente venait de rapporter, avec un cadrage etroit et des points d'arret obligatoires avant toute action irreversible. Ce mode a bien servi son but pendant la phase de decouverte — il a permis de detecter et corriger deux bugs reels (citation de commande PsExec, capture du code de sortie MSI) sans jamais les laisser se propager. `CODEX-PROMPTS-roadmap.md`, prepare en amont sous forme declarative, n'a en pratique pas ete suivi tel quel : le mode reactif a pris le dessus des que le travail a commence, ce qui est coherent avec la demarche mais rend le document initial partiellement obsolete.

Ce document adopte un mode different : des objectifs et des criteres de succes, sans prompt. L'intention est de donner suffisamment de cadrage pour qu'une session de travail autonome sache quand elle a fini et quand elle doit s'arreter, sans dicter la sequence exacte des commandes. La discipline d'arret avant toute action reelle sur une machine cible, elle, reste un invariant non negociable et s'applique a tout objectif ci-dessous qui touche une cible.

> La configuration physique reste inchangee pour le Sprint 1 : dispatch-01 (etabli de dev, hors domaine) comme poste d'execution, NRC023496 et NRC023437 comme seules cibles reelles disponibles. dispatch-02 (poste operateur joint a ds.nrc.ca) est prevue pour mardi et ouvre le Sprint 2.

---

## 1. Sprint 1 — Redefinition et completion des baselines (configuration actuelle)

Objectif general : corriger les angles morts identifies dans la revue avant d'ajouter de nouvelles capacites, en s'appuyant sur les deux memes machines cibles et sur dispatch-01 tel quel.

### 1.1 Baselines — separation des deux axes

**O1.1 — Refondre `docs\CAPABILITY-BASELINES.md` sur deux axes independants**

Critere(s) de succes :
- Le referentiel distingue explicitement la position domaine de l'operateur (le poste qui execute la sonde) de la position domaine de la cible (la machine sondee), plutot qu'un seul indice de palier 0-3.
- Chaque capture existante (palier 0 actuel, palier 1 actuel) est re-etiquetee retroactivement selon ces deux axes sans reinterpretation des donnees brutes deja collectees.
- Le document identifie explicitement la combinaison jamais encore observee (operateur joint a un domaine) comme l'angle mort principal, en anticipant le Sprint 2.

### 1.2 Baseline 0 — biais de preparation manuelle

**O1.2 — Documenter le biais introduit par la preparation manuelle prealable des cibles**

Critere(s) de succes :
- Les baselines existantes sur NRC023496/NRC023437 portent une mention explicite : capture faite apres un tour de preparation manuelle (pilotes, patchs Windows, winget), donc non representative d'un etat post-reimagage par defaut.
- Une decision est enregistree sur la necessite ou non de capturer une baseline sur une machine reellement vierge des que l'occasion se presente (pas necessairement dans ce sprint si aucune machine vierge n'est disponible).

*Objectif de documentation, pas de nouvelle capture obligatoire si aucune machine vierge n'est disponible cette semaine.*

### 1.3 Chemin winget — trancher plutot que laisser en suspens

**DECISION O1.3 (2026-09-11, validee par Andrei) — Chemin winget CONSERVE**

Evidence : C2 sur NRC052228 (mission DISP-WINGET-001) — winget absent/non
fonctionnel avant, reparation reussie via Method0 (winget-install assured
script), winget fonctionnel v1.29.290 apres, execution sous NT AUTHORITY\SYSTEM,
PsExec exit 0, JSON distant/local SHA-256 identiques.

Contexte / deviance actee : la capture pre-jonction (srn-conforme-
pre-domain-join) initialement requise n'est plus reproductible — NRC052228
etait deja jointe a ds.nrc.ca lors de l'execution. Le resultat est classe
srn-conforme-post-domain-join et n'est PAS comptabilise comme preuve
pre-jonction. Une revision O8 (capture pre-jonction sur machine image SRN
vierge) reste ouverte comme mission separee, non engagee.

Strategie operationnelle associee (validee Andrei) :
- ds.nrc.ca / res.nrc.gc.ca : preparation APRES jonction au domaine = chemin nominal.
- corp.nrc.gc.ca : etape manuelle prealable requise pour l'instant.
- Cibles hors domaine (WORKGROUP) : preparation a distance non validee,
  experimentale — test NRC022762 (compte admin frontline) refuse (IPC$/C$),
  TCP/445 accessible, donc pas de preuve d'impossibilite technique absolue,
  mais pas de chemin SMB admin prouve non plus.

Synthèse : « preparation post-jonction par defaut ; preparation hors domaine
experimentale et non validee ; procedure manuelle requise pour CORP ».

**O1.3 — Statuer explicitement sur le chemin winget de la chaine de deploiement**

Critere(s) de succes :
- [!] DECISION PRISE 2026-09-11 : chemin winget CONSERVE (evidence post-jonction NRC052228, voir haut de section). La branche « deprioritiser » precedente est archivee ci-dessous pour tracabilite ;
- Soit une installation reelle via winget reussit de bout en bout pour au moins une application avec un identifiant confirme, avec un signal D-SIG a l'appui ;
- Soit une decision explicite et documentee deprioritise ou retire temporairement le chemin winget du catalogue, avec la justification (aucune preuve de valeur face a la complexite ajoutee, observe absent sous SYSTEM en baseline 1, echantillon de test potentiellement biaise par la preparation manuelle).
- Dans les deux cas, `catalog.json` et `deploy.txt` refletent la decision de facon coherente plutot que de laisser un chemin non teste actif par defaut.

### 1.4 Generalisation du schema catalog.json / deploy.txt

**O1.4 — Etendre le schema d'application au-dela du cas MSI unique**

Critere(s) de succes :
- `catalog.json` supporte un type d'installeur explicite par application (msi, exe, msix ou equivalent), des arguments d'installation silencieuse propres a chaque application, et une methode de verification post-install parametrable (registre, version de fichier, script de detection personnalise) plutot que le chemin unique registre + msiexec actuel.
- Le nouveau schema est valide par au moins un DryRun contre une entree de type exe (installeur de test inoffensif ou simulation), sans toucher a une cible reelle.
- Les deux entrees existantes (Cisco, Entrust) restent fonctionnelles sans modification de comportement apres la migration de schema.

*Ce travail est un prerequis direct a l'ajout futur d'AutoCAD, Python, Anaconda, OpenStudio, EnergyPlus, DesignBuilder, Mendeley — ne pas ajouter ces logiciels avant que le schema les supporte proprement.*

### 1.5 Frontiere de perimetre

**O1.5 — Documenter la frontiere entre preparation de poste, deploiement applicatif tiers, et hors-scope**

Critere(s) de succes :
- Un document (nouveau ou section de `docs\DISPATCH-ARCH-v1.0.md`) classe explicitement trois categories : preparation post-reimagage (pilotes, jonction domaine), deploiement d'applications tierces demandees par les clients, et perimetre explicitement hors-scope (scripts CNRC de securite/gestion, push Altiris/MECM).
- Les applications deja nommees (Cisco, Entrust, AutoCAD, Python, Anaconda, OpenStudio, EnergyPlus, DesignBuilder, Mendeley) sont chacune classees dans une des trois categories.
- La regle de non-empietement sur Altiris/MECM et sur le script CNRC de securite est explicite, pas seulement implicite par l'absence de mention.

### 1.6 Dette technique PsExec

**O1.6 — Harmoniser `run-capability-baseline-remote.txt` avec le correctif de citation deja valide**

Critere(s) de succes :
- `run-capability-baseline-remote.txt` utilise le meme mecanisme d'encapsulation de payload que `run-deploy-remote.txt` (deja corrige et valide en Phase 5).
- Le correctif est revalide par une execution de sonde de capacite sur une cible deja connue (NRC023496 ou NRC023437), sans changement de resultat par rapport aux captures precedentes.

### 1.7 Gouvernance du depot Git — scoping des identifiants

**O1.7 — Empecher physiquement le push direct hors du canal de relais documente**

Critere(s) de succes :
- Confirmation explicite de la portee des identifiants Git actuellement disponibles depuis dispatch-01 (GitLab et GitHub) : est-ce que le poste peut techniquement pousser directement aujourd'hui ?
- Si oui, reconfiguration pour que seul le canal de relais documente (kbm-outbound vers le poste FST) dispose d'un acces en ecriture vers `origin/main` sur GitLab ; dispatch-01 conserve au plus un acces en lecture si necessaire au diagnostic.
- La nouvelle configuration est documentee, avec la raison (trois divergences GitLab/GitHub survenues durant les phases precedentes, toutes issues du meme contournement).

*Voir section 3 ci-dessous pour l'analyse d'opportunite de gittuf, ecartee au profit de cette mesure plus legere pour l'instant.*

---

## 2. Integration de la branche hypothese GLAL

`DISPATCH-PLUS-GLAL-HYPOTHESE-v0.1.md` reste une branche exploratoire non integree a la roadmap principale, et sa regle de gouvernance (aucun changement d'architecture reel sur Dispatch avant son propre GO/NOGO) est maintenue telle quelle. Cinq points etaient identifies comme ouverts dans cette hypothese ; voici leur disposition compte tenu de la redefinition des baselines en cours.

| Point ouvert (GLAL) | Disposition |
|---|---|
| Baseline GitLabC-reachability par palier | **Integre** au Sprint 1 et 2 — voir O2.1 ci-dessous. Cout marginal nul : la sonde de capacite existe deja et s'execute depuis la position operateur ; y ajouter un test de lecture GitLabC (git fetch, sans push) est une extension naturelle, exactement au moment ou le referentiel de baseline est deja en cours de refonte sur l'axe operateur. |
| Confirmation res.nrc.gc.ca / corp.nrc.gc.ca = Pending | **Report** — aucune action possible sans acces a ces paliers. Le statut Pending est simplement reconduit tel quel dans le referentiel refondu. |
| Maquette de latence poll -> execution | **Hors scope** pour ce cycle — prematuree tant que des donnees de reachability n'existent que sur un seul palier operateur (hors domaine). A revisiter une fois le Sprint 2 termine et si un deuxieme point de mesure (operateur joint au domaine) est disponible. |
| Decision gittuf complet vs allege | Traitee explicitement en **section 3** ci-dessous, independamment du reste de l'hypothese GLAL, car le probleme qui la motive (divergence GitLab/GitHub) est deja documente et concret dans Dispatch aujourd'hui, pas seulement hypothetique. |
| Renommage de « agent » (collision terminologique) | **Integre** au Sprint 1 — voir O2.2 ci-dessous. Cout marginal nul, evite une confusion croissante a mesure que la documentation s'etoffe. |

### 2.1 Baseline GitLabC-reachability depuis la position operateur

**O2.1 — Ajouter un controle de portee de connectivite GitLabC a la sonde de capacite, execute depuis la position operateur**

Critere(s) de succes :
- Un test en lecture seule (git fetch contre origin, ou une verification DNS/TCP equivalente si aucun clone local n'est disponible sur le poste testeur) est execute depuis dispatch-01 et documente dans le meme format que les autres capacites (succes/echec, comportement proxy/DNS observe).
- Le resultat est integre au referentiel a deux axes de la section 1.1, associe explicitement a la position operateur hors domaine.
- Aucun push, aucune ecriture vers GitLabC pendant ce test.

### 2.2 Hygiene terminologique

**O2.2 — Renommer la notion d'« agent » dans le contexte GLAL pour eviter la collision avec l'architecture IA de Dispatch**

Critere(s) de succes :
- Toute mention future de la branche GLAL utilise un terme distinct (par exemple *agent-reseau* ou *noeud-relais*) pour designer le poste operateur passif derriere une frontiere reseau, jamais « agent » seul.
- Une note explicite est ajoutee dans `DISPATCH-PLUS-GLAL-HYPOTHESE-v0.1.md` rappelant que « agent » dans le reste du projet Dispatch designe Codex, OpenCode ou Claude, jamais un noeud d'execution reseau.

---

## 3. Gouvernance du depot — evaluation d'opportunite de gittuf

Le probleme reel et documente : Codex a pousse directement vers GitHub a plusieurs reprises, en dehors du canal de relais decrit dans `CODEX-BRIEF.md`, causant une divergence de contenu entre GitLab et GitHub qui a necessite une comparaison commit-par-commit apres coup pour etre caracterisee. gittuf (via son journal RSL et ses regles de politique par reference) aurait rendu ce type de push non autorise detectable immediatement, voire bloque avant meme d'atteindre le forge.

**Evaluation : l'integration de gittuf n'est pas retenue pour ce cycle.** Trois raisons :

- Le modele de menace que gittuf adresse (forge central potentiellement compromis, plusieurs agents isoles sur des reseaux distincts ne pouvant pas se faire confiance mutuellement) ne correspond pas a la situation actuelle de Dispatch. GitHub n'est qu'un miroir de lecture pour le suivi externe du code ; GitLab reste la source de verite unique, deja consideree fiable. Il n'y a aujourd'hui qu'un seul agent de developpement (Codex) et un seul canal de relais, pas une topologie multi-agents/multi-reseaux isoles telle que GLAL la presuppose.
- Le probleme reellement survenu n'est pas un defaut de verification cryptographique apres coup, mais un exces de portee d'acces : Codex disposait d'identifiants capables de pousser directement alors que le protocole ne le prevoit pas. Ce probleme se resout entierement par un controle d'acces plus simple (retirer ou ne jamais accorder ces identifiants, voir O1.7) sans necessiter de nouvel outillage, de gestion de cles supplementaire, ni de politique declarative a maintenir.
- Le cout d'entretien de gittuf (rotation de cles, procedure de revocation, courbe d'apprentissage sur un outil recent sans historique de production interne) serait disproportionne par rapport au benefice marginal une fois le controle d'acces simple en place — ce cout est explicitement identifie comme un point d'incertitude dans `DISPATCH-PLUS-GLAL-HYPOTHESE-v0.1.md` lui-meme (section 3, point 3).

**Decision : traiter la cause reelle (portee des identifiants, objectif O1.7) maintenant ; laisser gittuf comme option evaluee et explicitement ecartee pour ce cycle, a reconsiderer uniquement si Dispatch+ (topologie multi-reseaux isoles avec plusieurs postes operateurs ne pouvant pas se faire confiance mutuellement) franchit un jour son propre GO/NOGO.**

---

## 4. Sprint 2 — dispatch-02 et l'axe operateur (a partir de mardi)

Prerequis : creation de dispatch-02, poste Windows joint au domaine ds.nrc.ca, distinct de dispatch-01. Ce sprint comble directement l'angle mort identifie en O1.1 : aucune capture n'existe encore avec un operateur lui-meme membre d'un domaine.

### 4.1 Capture operateur joint au domaine

**O4.1 — Executer la sonde de capacite depuis dispatch-02 en tant qu'operateur, pas seulement contre une cible distante**

Critere(s) de succes :
- La sonde de capacite tourne localement sur dispatch-02 (comportement CB/CLM/IEX/HTTPListener/winget/proxy observe depuis un poste qui est lui-meme sur ds.nrc.ca), et non plus seulement via PsExec contre une cible distante depuis un operateur hors domaine.
- Le resultat est compare explicitement a trois references deja disponibles : dispatch-01 (operateur hors domaine), et les captures existantes sur NRC023496/NRC023437 (cible joint au domaine, sondee depuis un operateur hors domaine) — permettant enfin de distinguer ce qui tient a la position de l'operateur de ce qui tient a la position de la cible.

### 4.2 GitLabC-reachability depuis dispatch-02

**O4.2 — Reexecuter le controle GitLabC-reachability (O2.1) depuis dispatch-02**

Critere(s) de succes :
- Le meme controle en lecture seule est execute depuis la nouvelle position operateur, et le comportement proxy/DNS est compare a celui observe depuis dispatch-01.

### 4.3 Mise a jour du referentiel

**O4.3 — Consolider le referentiel de baselines a deux axes avec les nouvelles donnees**

Critere(s) de succes :
- `docs\CAPABILITY-BASELINES.md` reflete desormais au moins trois combinaisons observees (operateur hors domaine / cible hors domaine ; operateur hors domaine / cible domaine ds.nrc.ca ; operateur domaine ds.nrc.ca / cible domaine ds.nrc.ca), avec un ecart explicite documente pour chaque combinaison encore manquante.

---

## 5. Hors scope pour ce cycle — explicitement reporte

- Baselines sur les paliers res.nrc.gc.ca et corp.nrc.gc.ca — bloquees par l'acces, statut Pending reconduit sans action possible pour l'instant.
- Maquette de latence GLAL — prematuree tant qu'un deuxieme point de mesure de reachability n'existe pas (voir section 2).
- gittuf (implementation complete ou allegee) — ecarte pour ce cycle, decision documentee en section 3.
- Tout changement d'architecture reel sur Dispatch au nom de l'hypothese Dispatch+/GLAL — reste explicitement interdit tant que son propre GO/NOGO n'est pas franchi, conformement a sa regle de gouvernance.
- Redefinition de la dimension D-SIG coverage pour Win32 multi-utilisateur — deprioritisee tant qu'une deuxieme application n'a pas ete menee a bout reel (Entrust reste bloque sur sa detection).
- Historique et calcul de tendance D-SIG entre plusieurs cycles — deprioritise tant que le volume de cycles reels reste trop faible pour qu'une tendance ait un sens.

---

## 6. Ordre d'execution recommande

Les objectifs du Sprint 1 (section 1) et l'integration GLAL de portee immediate (section 2) ne dependent pas de dispatch-02 et peuvent commencer des maintenant, dans un ordre relativement libre a l'exception de deux dependances explicites :

- **O1.4** (generalisation du schema) devrait preceder tout ajout futur de nouvelles applications au catalogue — ne pas ajouter AutoCAD/Anaconda/etc. avant que ce travail soit termine.
- **O1.7** (scoping des identifiants) devrait etre traite avant toute nouvelle session de publication vers GitLab/GitHub, pour eviter une quatrieme divergence pendant que les sprints suivants avancent.

Le Sprint 2 (section 4) demarre mardi, des que dispatch-02 est provisionnee et jointe au domaine ds.nrc.ca — il ne bloque pas le demarrage du Sprint 1, mais son objectif O4.1 est la piece manquante la plus importante identifiee par la revue methodologique.

---

## 7. Sprint 3 — Generalisation du schema, contexte d'execution reel et premier deploiement elargi

Etat au 2026-09-08 : le Sprint 2 est clos (O4.1-O4.3), le referentiel a deux axes compte trois combinaisons observees, et GitLab == GitHub == `83d235d` (miroir en fast-forward, arbres identiques, aucune autre branche/tag touchee). Le relais d'echange vit desormais sur dispatch-02 (NRC023499, VM 112). Ce sprint porte sur ce qui manque pour ajouter de nouvelles applications et pour passer d'une sonde en lecture seule a un deploiement reel.

### 7.1 Generalisation du schema (report de O1.4, prerequisite applications)

**S3.1 — Etendre `catalog.json` / `deploy.txt` au-dela du cas MSI unique**

Critere(s) de succes :
- `catalog.json` supporte un type d'installeur explicite par application (msi, exe, msix ou equivalent), des arguments d'installation silencieuse propres a chaque application, et une methode de verification post-install parametrable (registre, version de fichier, script de detection personnalise).
- Le nouveau schema est valide par au moins un DryRun contre une entree de type exe (installeur de test inoffensif ou simulation), sans toucher a une cible reelle.
- Les deux entrees existantes (Cisco, Entrust) restent fonctionnelles sans modification de comportement apres la migration de schema.

*Ne pas ajouter AutoCAD, Python, Anaconda, OpenStudio, EnergyPlus, DesignBuilder ou Mendeley avant que ce travail soit termine.*

### 7.2 Contexte d'execution reel (report Phase 4 hors-sprint)

**S3.2 — Tester l'acces au partage dans le contexte d'execution reelle de Dispatch**

Critere(s) de succes :
- La position du partage de paquets est resolue depuis le compte sous lequel le deploiement s'execute vraiment (operateur de domaine), et non seulement depuis la session interactive de configuration.
- Le comportement d'acces observe (permissions, contournement de compte local le cas echeant) est documente dans le referentiel a deux axes.

### 7.3 Premier deploiement reel elargi

**S3.3 — Mener Entrust a bout reelle (levee du blocage de detection Uninstall)**

Critere(s) de succes :
- Une installation reelle d'Entrust est executee et verifiee de bout en bout, y compris la detection du desinstalleur qui bloquait la dimension D-SIG multi-utilisateur (aucun instalateur execute sans point d'arret).
- Le resultat alimente la dimension D-SIG coverage pour Win32 multi-utilisateur, deprioritisee jusqu'a present faute de deuxieme application reelle.

### 7.4 Reeligibilite latence GLAL

**S3.4 — Reexaminer la maquette de latence poll -> execution, desormais eligible**

Critere(s) de succes :
- Une decision documentee (faire ou rester en Pending) est prise sur la maquette de latence, maintenant que deux points de mesure de reachability existent (operateur hors domaine puis domaine).
- Si retenue, la maquette reste confinee au lab et ne touche aucune cible reelle.

---

## 8. Hors scope pour le Sprint 3 — reconduit

- Baselines sur les paliers res.nrc.gc.ca et corp.nrc.gc.ca — bloquees par l'acces, statut Pending reconduit sans action possible pour l'instant.
- gittuf (implementation complete ou allegee) — ecarte pour ce cycle, decision documentee en section 3.
- Tout changement d'architecture reel sur Dispatch au nom de l'hypothese Dispatch+/GLAL — reste explicitement interdit tant que son propre GO/NOGO n'est pas franchi.
- Historique et calcul de tendance D-SIG entre plusieurs cycles — deprioritise tant que le volume de cycles reels reste trop faible.
- Toute modification de `coding-agent` ou de l'hypothese GLAL — non integree, sa regle de gouvernance (GO/NOGO) est maintenue.
