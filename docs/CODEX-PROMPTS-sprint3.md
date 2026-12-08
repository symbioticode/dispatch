# CODEX — PROMPT SPRINT 3

**FST Team, NRC-CNRC | Document interne | 2026-09-08**
*Base documentee : `docs/Dispatch-Plan-Prochains-Sprints.md`, section 7. Conditions requises verifiees.*

---

## Etat canonique au demarrage

- GitLab main : `83d235d380715e50206a6fa507388f4201a601da`
- GitHub main : `83d235d380715e50206a6fa507388f4201a601da` (miroir, fast-forward, arbres identiques)
- GitLab est la source de verite ; seul le canal de relais FST (kbm-outbound depuis dispatch-02,
  NRC023499 / VM 112, enregistrement `.ssh\opencode`) dispose d'un acces en ecriture `origin/main`.
- Referentiel de baselines a deux axes : 3 combinaisons observees (Sprints 1 et 2),
  angle mort restant : operateur domaine -> hors domaine / CORP / res / corp.
- Sprint 1 (objectifs O1.1-O1.3, O1.5-O1.7, O2.1, O2.2) et Sprint 2 (O4.1-O4.3) clos.
- **O1.4 reste a livrer.**

## Regles invariantes

1. **Aucune action irreversible sur une machine cible reelle sans point d'arret explicite** et
   validation de l'etape precedente. La discipline de lecture seule est maintenue partout sauf
   mention contraire dans un objectif.
2. **Hostnames toujours, jamais les IPs** dans Git, fixtures, paquets ou rapports. Aucun secret
   ni adresse de transport journalise.
3. Aucun push vers GitHub. GitLab d'abord : relay applique, confirme/fetch/compare GitLab, puis
   miroir de l'objet GitLab exact vers GitHub (fast-forward, sans force).
4. Ne pas toucher a la gouvernance gittuf (ecartee), ni a l'hypothese GLAL (GO/NOGO non franchi).
5. Ne pas ajouter AutoCAD, Python, Anaconda, OpenStudio, EnergyPlus, DesignBuilder, Mendeley
   avant que S3.1 (schema multi-type) soit termine et valide.
6. `catalog.json`, `deploy.txt` et le referentiel refletent chaque decision de facon coherente.

## Perimetre du prompt

Executer les cinq objectifs ci-dessous dans l'ordre indique. S'arreter au point d'arret AP1 apres
S3.1, avant de poursuivre vers S3.2/S3.3. Livrer a la fin du sprint : un paquet compatible avec le
canal de relais (voir « Livrables »).

---

## S3.1 — Generalisation du schema catalog.json / deploy.txt (report O1.4)

**Objectif :** etendre le schema d'application au-dela du cas MSI unique, sans changement de
comportement sur Cisco et Entrust.

Criteres de succes :
- `catalog.json` supporte : un type d'installeur explicite par application (msi, exe, msix ou
  equivalent), des arguments d'installation silencieuse propres a chaque application, une methode
  de verification post-install parametrable (registre, version de fichier, script de detection
  personnalise) — au lieu du chemin unique registre + msiexec.
- Le nouveau schema est valide par **au moins un DryRun** contre une entree de type exe
  (installeur de test inoffensif ou simulation). Aucune cible reelle n'est touchee.
- Cisco et Entrust restent fonctionnels sans modification de comportement apres migration.
- Effort de schema comprenant un exemple de chaque type (msi, exe, et au sens du schema msix si
  l'entree le permet formellement).

### Point d'arret AP1
Valider S3.1 explicitement (DryRun exe passe, Cisco/Entrust inchanges, schema documente) avant
toute execution reelle. Aucun pas vers S3.2/S3.3 sans cette validation rapportee.

---

## S3.2 — Contexte d'execution reelle : acces au partage

**Objectif :** tester l'acces au partage de paquets depuis le contexte d'execution reelle de
Dispatch (operateur de domaine), pas seulement depuis la session interactive de configuration.

Criteres de succes :
- La position du partage est resolue et testee depuis le compte sous lequel le deploiement
  s'execute reellement (operateur domaine), documentee dans `docs/CAPABILITY-BASELINES.md` sur
  l'axe operateur.
- Le comportement d'acces observe (permissions, contournement de compte local / echec, reussite)
  est compare aux references des Sprints 1 et 2.
- Aucune modification de configuration reelle n'est apportee sans etre listee dans le rapport.

---

## S3.3 — Premier deploiement reel elargi : Entrust a bout

**Objectif :** lever le blocage qui tenait Entrust au statut « bloque sur sa detection » et mener
une installation reelle verifiee de bout en bout.

Criteres de succes :
- La detection du desinstalleur Uninstall Entrust — verrou de la dimension D-SIG coverage Win32
  multi-utilisateur — est traitee : soit la methode de detection est etendue (registre, Uninstall,
  version de fichier) et documentee, soit une decision explicite de contournement est enregistree
  avec justification.
- Une installation reelle d'Entrust est executee et verifiee de bout en bout (signal D-SIG a
  l'appui), apres point d'arret AP2 explicite autorisant l'execution reelle.
- Le resultat alimente la dimension D-SIG coverage Win32 multi-utilisateur (deux applications
  reelles desormais : Cisco, Entrust).

### Point d'arret AP2
Avant toute execution reelle d'installation : rapporter precisement la commande reelle, la cible,
l'installeur, la methode de verification, et obtenir validation. Aucune installation reelle sans
ce point d'arret franchi.

---

## S3.4 — Reeligibilite de la maquette de latence GLAL

**Objectif :** statuer sur la maquette de latence poll->execution, desormais eligible (deux points
de mesure de reachability existent : operateur hors domaine puis operateur domaine).

Criteres de succes :
- Une decision documentee (faire / rester Pending) est prise dans `docs/DISPATCH-PLUS-GLAL-HYPOTHESE-v0.1.md`.
- Si retenue, la maquette reste confinee au lab et ne touche aucune cible reelle ; le cout en
  tokens et en temps est estime avant tout developpement.

---

## S3.5 — Miroir GitHub (fin de sprint)

**Objectif :** lorsque GitLab main a avance avec les livrables du Sprint 3, synchroniser le miroir
GitHub exactement sur l'objet GitLab, dans l'ordre de gouvernance documente.

Criteres de succes :
- GitLab verifie, compare, puis miroir GitHub en fast-forward sans force ; arbres identiques ;
  confirmation `CONFIRMATION-GITHUB-MIRROR-<sha>.txt` deposee dans kbm-outbound.
- Aucune autre branche ni tag modifie.

---

## Livrables (paquet de fin de sprint, canal de relais)

- `APPLY.md` : liste les fichiers, les chemins, les commandes reelles (dry-runs et reels), et les
  points d'arret franchis.
- `catalog.json` migre et valide (S3.1) ; `deploy.txt`/`run-deploy-remote.txt` coherents selon
  les decisions (winget conserve deprioritise, cf. O1.3).
- `docs/CAPABILITY-BASELINES.md` : axe operateur mis a jour (S3.2, S3.3).
- `docs/DISPATCH-PLUS-GLAL-HYPOTHESE-v0.1.md` : decision S3.4 enregistree.
- `VALIDATION.md` : chaque critere de succes relie a une preuve (sortie, hash, fixture).
- SHA-256SUMS + secret scan (aucun « PRIVATE-TOKEN » reel ; swipe sur fixtures).
- Message de commit propose a l'identique de GitLab (message + objet exact).

## Rapport d'arret (mode sans prompt qui a fait la force des sprints 1-2)

Structure de rapport attendue a chaque point d'arret : ce qui a ete fait, ce qui a ete observe
(reussite/echec), ce qui demanderait validation, et la prochaine commande prevue. S'arreter des
qu'une action reelle (installation, jonction, push hors relais) demande une decision non
documentee.