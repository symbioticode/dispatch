# MISSION — DISP-AUTH-001 — Isoler la cause de l'echec d'authentification admin sur NRC022762

## 0. Metadonnees
Mission ID : DISP-AUTH-001
Date de creation : 2026-09-11
Auteur / Agent : Claude (revue/architecture) — execution par Codex depuis dispatch-02
Projet : Dispatch — FST Team, NRC-CNRC
Statut : **CLOTUREE** (2026-09-11, decision Andrei) — O1 documente, O2 abandonne
Source de verite : aucun fichier depot modifie par cette mission (test d'authentification uniquement)

## 1. Contexte

Lors de DISP-WINGET-001, la connexion admin (`C$`/`IPC$`) vers NRC022762 avec le
compte local `frontline` a echoue (`Access is denied`), alors que la meme approche
depuis dispatch-02 vers NRC052228 (jointe a `ds.nrc.ca`) a reussi. Une hypothese a
ete avancee : le poste operateur devrait etre dans le meme domaine que la cible pour
que l'authentification admin fonctionne.

Une explication alternative, tout aussi plausible et non testee, existe : Windows
applique par defaut `LocalAccountTokenFilterPolicy` (0), qui restreint l'acces admin
reseau (`C$`, `IPC$`) aux comptes locaux **non integres** (tout sauf le compte
`Administrator` RID-500 natif) sur une machine **hors domaine**. Si NRC022762 est en
WORKGROUP au moment du test, l'echec du compte `frontline` s'expliquerait entierement
par cette politique, independamment du poste operateur utilise (dispatch-01 aurait
probablement echoue de facon identique avec ce meme compte).

Ces deux hypotheses partagent la meme observation (n=1 succes, n=1 echec, deux
variables changent en meme temps : le compte utilise ET le statut domaine de la
cible) et ne peuvent pas etre departagees sans un test dedie. Cette mission isole une
seule variable a la fois.

Cette mission est volontairement etroite : elle ne touche ni `fstupdate.txt`, ni
DISP-WINGET-001, ni aucun fichier verisonne du depot. Elle ne fait qu'authentifier et
lire, jamais executer de logique applicative sur la cible.

## 2. Objectif general

Determiner si l'echec d'authentification admin observe sur NRC022762 est cause par
(a) `LocalAccountTokenFilterPolicy` (restriction de compte local, independante du
domaine de l'operateur), ou par (b) autre chose (permissions du compte, ACL reseau,
ou effectivement une contrainte liee au domaine de l'operateur) — sans presumer
laquelle avant le test.

## 3. Objectifs detailles

- [O1] Reproduire l'echec connu : `net use \\NRC022762\IPC$` avec le compte local
  `frontline` depuis dispatch-02, capturer le code d'erreur Win32 exact (pas
  seulement "Access is denied" en texte libre).
- [O2] Tester le meme acces avec le compte integre `NRC022762\Administrator`
  (RID-500 natif) depuis dispatch-02, si et seulement si Andrei confirme que ce mot
  de passe est disponible et autorise a etre utilise pour ce test.
- [O3] Si O2 reussit la ou O1 a echoue : la difference de resultat isole le compte
  (non integre vs RID-500), pas le domaine de l'operateur — ce qui refuterait
  l'hypothese "operateur doit etre dans le meme domaine que la cible" telle que
  formulee.
- [O4] Si O2 echoue de facon identique a O1 : la piste compte est ecartee ; documenter
  l'echec exact et proposer le prochain test (verification directe de
  `LocalAccountTokenFilterPolicy` via un canal deja fonctionnel, si un existe).
- [O5] Documenter le resultat dans `docs/CAPABILITY-BASELINES.md` comme observation
  ciblee, sans modifier les baselines existantes ni en tirer de regle generale sur la
  base d'un seul point de mesure supplementaire.

## 4. Protocole a observer

### Setup
- Execution depuis dispatch-02 uniquement (deja utilise pour DISP-WINGET-001,
  contexte deja valide).
- Aucune modification de compte, aucune reinitialisation de mot de passe, aucune
  creation de compte. Le mot de passe `Administrator` de NRC022762, s'il est
  utilise, est fourni par Andrei et n'est jamais journalise ni ecrit dans un fichier
  versionne.
- Hostname canonique `NRC022762` uniquement dans tout document ou rapport ; toute
  adresse IP reste une variable d'execution transitoire.

### Metriques a capter
1. Code d'erreur Win32 exact pour O1 (compte `frontline`) et O2 (`Administrator`),
   pas seulement le message traduit.
2. Succes ou echec de l'authentification pour chaque compte teste.
3. Si authentification reussie : confirmation en lecture seule uniquement (ex.
   `Test-Path \\NRC022762\C$`), jamais d'ecriture ni d'execution de logique
   applicative.

## 5. Procedure / Etapes

### Partie A — Preparation
[A1] Confirmer aupres d'Andrei que le mot de passe du compte integre
`NRC022762\Administrator` est disponible et que son usage pour ce test precis est
autorise. Sans cette confirmation, executer uniquement O1 (reproduction de l'echec
connu) et s'arreter la.

### Partie B — Verifications prealables
[B1] Confirmer qu'aucune IP n'est ecrite dans le rapport de mission — hostname
canonique uniquement.
[B2] Confirmer qu'aucune commande de cette mission n'ecrit, ne modifie, ni n'installe
quoi que ce soit sur NRC022762 — authentification et lecture seule.

### Partie C — Execution / Observation
[C1] Depuis dispatch-02 :
```powershell
net use \\NRC022762\IPC$ /user:NRC022762\frontline *
```
Capturer le code de retour exact et le message d'erreur complet, puis
`net use \\NRC022762\IPC$ /delete` pour nettoyer.

[C2] Si A1 est confirme, depuis dispatch-02 :
```powershell
net use \\NRC022762\IPC$ /user:NRC022762\Administrator *
```
Capturer le code de retour exact. Si succes :
```powershell
Test-Path \\NRC022762\C$
```
(lecture seule, aucune ecriture), puis
```powershell
net use \\NRC022762\IPC$ /delete
```

## 6. Ce que Codex doit faire
1. Executer O1 (C1) dans tous les cas.
2. Executer O2 (C2) uniquement si Andrei a confirme A1 explicitement avant.
3. Rapporter les deux codes d'erreur Win32 exacts, cote a cote, sans interpretation
   premature.
4. Ne rien ecrire dans `docs/CAPABILITY-BASELINES.md` sans validation explicite du
   resultat par Andrei — proposer le texte, ne pas le committer directement.

## 7. Criteres de succes
- [ ] Code d'erreur Win32 exact captalise pour le compte `frontline` (O1).
- [ ] Si autorise : code d'erreur Win32 exact capture pour `Administrator` (O2).
- [ ] Conclusion explicite : la difference observee isole le compte, ou n'isole rien
      (echec identique dans les deux cas), sans affirmer une conclusion sur le
      domaine de l'operateur que ce test ne peut pas trancher a lui seul.
- [ ] Aucune mutation, aucune ecriture, aucune execution applicative sur NRC022762.

## 8. Interdictions
- Ne pas modifier, reinitialiser, ni creer de compte sur NRC022762.
- Ne pas ecrire ou executer de logique applicative sur NRC022762 — authentification
  et lecture seule strictement.
- Ne pas presumer la conclusion avant le test — les deux hypotheses (compte vs
  domaine operateur) restent ouvertes jusqu'a resultat.
- Ne pas modifier `fstupdate.txt`, DISP-WINGET-001, ni tout autre fichier de mission
  en cours.
- Ne pas commiter la mise a jour de `docs/CAPABILITY-BASELINES.md` sans validation
  explicite d'Andrei.
- Ne pas inscrire d'adresse IP dans le rapport de mission ou tout document
  versionne — hostname canonique uniquement.

## 9. Placeholders reutilisables
[DECISION_CRITIQUE] : **TRANCHÉ** (2026-09-11) — les comptes `Administrator`
locaux ne sont plus la norme ; apres la phase de preparation, ils disparaissent
au profit des comptes admin de domaine. O2 n'a donc pas de raison d'etre sur une
cible preparee : le test d'un credential natif local est hors-realite
operationnelle. A documenter dans `DISPATCH-ARCH-v1.0.md` : la preparation
post-reimaging cible les comptes admin de domaine, pas les comptes locaux.

## 10. Format attendu
Rapport de mission : `mission-DISP-AUTH-001-journal.md`
Livrables :
- Codes d'erreur Win32 exacts pour O1 (et O2 si autorise), rapportes textuellement
- Proposition de texte pour `docs/CAPABILITY-BASELINES.md` (non committe sans validation)

## 11. Historique d'execution (REV2 — 2026-09-11)

### Tentative 1 — O2 `Administrator` (Credential Manager tel quel)
- Credential Manager contient `NRC022762\Administrator`.
- `net use` rejette le nom/mot de passe enregistre ; Windows tente une saisie
  interactive (impossible en session non interactive).
- Code Win32 final : **1223 — operation annulee (ERROR_CANCELLED)**.
- `C$` non teste (IPC$ non authentifie) ; session reseau nettoyee ; aucune mutation.
- RDP non concluant (desactivation RDP independante de SMB).
- Conclusion partielle : aucune preuve de restriction UAC distante ; premier
  indicateur = probleme de credential/compte/mot de passe.

### Tentative 2 — O2 `Administrator` apres `UAC` mis a 0 (cote cible)
- Meme resultat : echec, message « mot de passe ou nom d'utilisateur invalide »,
  code Win32 final **1223** (saisie interactive annulee).
- `C$` toujours non teste.
- **Le blocage intervient au niveau du credential, avant le filtrage du jeton
  administrateur** — la modification UAC n'a pas change le resultat.
- Caveat : UAC=0 n'est pas equivalent a `LocalAccountTokenFilterPolicy`, et
  certaines modifications UAC requierent un redemarrage.

### Etat courant
- **O1** (`frontline`) : **SUCCES** — IPC$ authentifie (exit 0), `C$` toujours
  refuse. Ne distingue pas encore non-admin vs jeton admin filtre.
- **O2** (`Administrator`) : toujours blocage credential (1223) — inconclusif.
- **A1** : credential `Administrator` natif fonctionnel toujours manquant.

### Tentative 3 — O2 `Administrator` apres correction credential (2026-09-11)
- Credential verifie et mis a jour (« idem ») par Andrei, puis re-test Codex.
- **Toujours refuse** : compte `NRC022762\Administrator`, connexion `IPC$` echec,
  message « nom d'utilisateur ou mot de passe invalide », code Win32 final
  **1223** (apres tentative de saisie interactive), `C$` non teste, aucune session
  reseau creee, nettoyage sans effet.
- Probleme **antérieur au filtrage UAC**. Causes restantes les plus probables :
  1. mot de passe encore incorrect ;
  2. nom reel de la machine different de `NRC022762` ;
  3. compte integre renomme ;
  4. compte `Administrator` toujours desactive ;
  5. credential mis a jour dans un **autre contexte Windows** que celui de Codex.
- Aucune modification distante effectuee.

### Tentative 4 — O1 `frontline` rejoue (2026-09-11, apres correction creds + UAC)
- Rapport : `REPONSE-DISP-AUTH-001-O1.txt` (SHA `77B4E436...`) — valide MATCH.
- `net use \\NRC022762\IPC$` avec credential `frontline` : **SUCCES**,
  `$LASTEXITCODE = 0`, aucun code Win32 (pas d'erreur), session supprimee.
- `Test-Path \\NRC022762\C$` pendant la session authentifiee : `Access is denied`.
- Preconditions modifiees depuis l'observation initiale : mot de passe `frontline`
  corrige + UAC cible change — le run ne reprend pas les conditions initiales.
- Conclusion bornee : l'echec d'authentification initial n'est plus reproduit,
  mais l'authentification IPC reussie **n'accorde pas** l'acces au partage admin.
  Ce resultat unique ne distingue pas un compte non-administrateur d'un jeton
  admin filtre. O2 reste requis pour isoler la variable.
- Aucune mutation distante ; aucune IP retenue dans le rapport.

## 12. Conclusion de clôture (2026-09-11, decision Andrei)

- **O1 livre** : `frontline` s'authentifie sur `IPC$` (exit 0) mais `C$` reste
  `Access is denied`. Observation ciblee, sans regle generale (n=1 mesure,
  preconditions changees).
- **O2 ABANDONNE** : les comptes `Administrator` locaux ne sont plus la norme —
  apres la phase de preparation, ils disparaissent au profit des comptes admin
  de domaine (`ds.nrc.ca`). Un credential natif local n'est pas representatif
  d'une cible preparee ; l'hypothese `LocalAccountTokenFilterPolicy` n'est donc
  pas testable via un compte local integre sur ce type de cible.
- **Lecon operationnelle** : l'acces admin a une cible preparee passe par un
  **compte admin de domaine**, pas par un compte local. La matrice de position
  domaine (DISPATCH-ARCH) refletera ce principe — preparation post-jonction +
  comptes domaine = chemin nominal.
- Aucune mutation distante effectuee sur `NRC022762` pendant toute la mission.
- `CAPABILITY-BASELINES.md` : proposition de texte preparee par Andrei (section
  13), a appliquer seulement au commit suivant — non committe par la mission.

## 13. Proposition CAPABILITY-BASELINES.md (a valider avant commit)

> **Observation ciblee — DISP-AUTH-001 (2026-09-11, vaut point de mesure,
> pas regle generale)** : sur `NRC022762` (hors domaine, compte local
> `frontline`), l'authentification `IPC$` reussit (exit 0) mais l'acces au
> partage admin `C$` est refuse (`Access is denied`) meme avec un compte local
> qui se connecte. Apre`s la phase de preparation, les comptes `Administrator`
> locaux disparaissent au profit des comptes admin de domaine : l'acces admin a
> une cible preparee passe par un compte de domaine, pas par un compte local.
> La combinaison « operateur domaine → cible hors domaine » reste donc non
> exploitable par `C$` pour un compte local ; le chemin nominal reste la
> preparation post-jonction avec des comptes admin de domaine.
