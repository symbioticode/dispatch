# MISSION — DISP-H25-006 — Accès HTTPS authentifié et lecture seule à la console DISPATCH-25H2

## 0. Métadonnées
Mission ID : DISP-H25-006
Projet : Dispatch — FST Team, NRC-CNRC
Statut : ACTIF — **ouverte, non exécutée**
Dépendance : DISP-H25-001 (console), DISP-H25-005 (serveur SSH en clé publique uniquement)
Source de vérité : GitLabC `fst/dispatch` (main). Publication via le relais uniquement.

## 1. Objectif et contexte observé

Objectif : permettre aux techniciens des bâtiments de **consulter le statut** de la mise à jour 25H2 de leurs machines, sans modifier les cibles et sans exposer la console nue sur le réseau.

Faits observés sur `NRC063774` :
- La console écoute uniquement sur `http://localhost:18092/` (`simulate=false`, 37 machines DSNRCCA). Elle n'a **aucune authentification propre**.
- Le serveur SSH est actif en **clé publique uniquement** (`PasswordAuthentication no`, `KbdInteractiveAuthentication no`) avec deux clés autorisées ; une seule clé privée connue (Andrei). Le tunnel individuel ne répond donc pas au besoin multi-utilisateurs.
- nginx n'est **pas installé** (ni commande, ni service, ni répertoire).
- Aucun écoute sur 443 ; aucune règle pare-feu entrante active pour 443.
- Le port 80 est occupé par le système (PID 4) — ne pas le réutiliser.
- Un certificat exploitable existe : `CN=NRC063774.ds.nrc.ca`, valide jusqu'au 2027-08-14, avec clé privée, empreinte `CD008E0BBDD20EA604EF8B51571EEAAC524DE3A1`.

## 2. Architecture proposée (à valider avant exécution)

```
Technicien (bâtiment)
   |  HTTPS 443 + authentification
   v
nginx sur NRC063774  -- TLS avec le certificat existant
   |  GET  / , /health , /machines , /export.csv
   v
http://127.0.0.1:18092/   (console inchangée, loopback uniquement)

POST /run  -> 403 par nginx  (aucune action depuis le proxy)
```

La console reste liée à la boucle : nginx est le seul frontal. L'accès SSH reste disponible pour l'administration, en clé publique uniquement.

### Mode lecture seule
Le point de contrôle est **nginx**, pas la console : toutes les méthodes autres que GET vers `/run` sont refusées avec 403 ; les routes GET de lecture sont autorisées. Aucune modification du code de la console n'est nécessaire pour cette première étape. Une vue dédiée « statut par bâtiment » pourra être ajoutée ensuite par une mission distincte.

**Droits des utilisateurs : aucun n'a besoin d'être administrateur de domaine.** Avec le basic auth retenu, les identités vivent dans un fichier de mots de passe local à nginx (`htpasswd`) : ce ne sont pas des comptes Windows, pas des comptes Active Directory, et ils n'ouvrent aucune session sur `NRC063774`. Les utilisateurs ont seulement besoin de joindre `NRC063774.ds.nrc.ca:443` et de connaître leurs identifiants. Le processus nginx est le seul à accéder à la boucle `127.0.0.1:18092`. Le privilège administrateur reste réservé au compte qui a lancé la console et au serveur SSH, pas aux lecteurs.

**Format des hash (limite connue) :** bcrypt n'étant pas disponible et aucun paquet externe n'étant ajouté, les hashes sont au format nginx `{SHA}` (SHA-1 en base64), avec des mots de passe aléatoires de 24 caractères. Cela reste compatible nginx, mais devra être migré vers bcrypt dans une mission distincte dès qu'une source approuvée sera disponible. Aucun mot de passe en clair n'est écrit dans le dépôt, le paquet de relais ou le journal.

**Authentification AD (évaluée le 2026-12-08, non retenue pour cette mission) :** le binaire nginx officiel Windows ne prend pas en charge l'authentification intégrée Windows/Kerberos de façon native. Les voies possibles sont : `auth_request` vers un validateur LDAPS externe (nouveau service, compte de service least-privilege, approbation de sécurité), IIS avec Windows Authentication + ARR (IIS non installé), module LDAP tiers (recompilation exclue), SSO KBM/Guacamole/PocketID (VM hors service), ou mTLS avec PKI. Aucune n'est un simple réglage : une mission d'architecture distincte serait nécessaire. Le basic auth local reste donc le mécanisme retenu pour cette étape.

## 3. Décisions requises avant tout changement

| # | Décision | Pourquoi |
|---|---|---|
| D1 | **TRACHEE 2026-12-08** : basic auth local | Comptes dédiés sur `NRC063774`, hash hors dépôt, ACL verrouillée. SSO écarté (VM KBM+ down), mTLS écarté (PKI à créer). |
| D2 | **TRACHEE 2026-12-08** : 9 identités locales nginx générées : Ahsan, Brian (portée déclarée SNR/CORP seulement) ; Kevin, Derek, Hassan, Michel, Scott, Sean, Andrei (portée déclarée LEGACY/SNR/CORP) | Aucun compte du domaine, aucun droit administrateur, aucun accès Windows interactif requis. La portée déclarée n'est **pas appliquée** par le basic auth : tous les comptes voient la même console en lecture seule. |
| D3 | **TRACHEE 2026-12-08** : binaire officiel nginx.org + service | Téléchargement source officielle, SHA-256 vérifié, persistance via service ; le wrapper exact reste a valider avant installation. |
| D4 | Périmètre réseau de la règle pare-feu 443 — **EN ATTENTE** | Profil Domain et périmètre a préciser ; aucun IP ne sera écrit dans le dépôt. |
| D5 | Confirmation que la console ne doit jamais être exposée sans ce frontal | Condition de sécurité non négociable |

## 4. Objectifs

- [O1] Valider D1–D5 par écrit avant toute installation.
- [O2] Installer nginx depuis une source approuvée, vérifier signature/SHA-256, consigner la version.
- [O3] Écrire `nginx.conf` : écoute 443 uniquement, TLS avec le certificat existant, `proxy_pass` vers la boucle, refus des POST, en-têtes de sécurité de base, journalisation sans IP dans les fichiers versionnés.
- [O4] Configurer l'authentification retenue ; aucun mot de passe en clair dans le dépôt ; secrets hors Git.
- [O5] Activer la règle pare-feu 443 selon D4, sans toucher à la règle SSH ni au port 18092.
- [O6] Vérifier : poignée de main TLS, défi d'authentification, GET autorisé, POST refusé (403), console injoignable directement hors de la boucle, SSH toujours en clé uniquement.
- [O7] Documenter : `JOURNAL.md`, runbook d'exploitation, paquet de relais `kbm-outbound\gitlab_commit\h25_nginx_readonly`, rollback complet.

## 5. Interdictions

- Ne pas exposer la console sur toutes les interfaces, ne pas modifier son `HttpListener`.
- Ne pas autoriser `POST /run` through le frontal, ne pas contourner la confirmation des actions réelles.
- Ne pas activer le mot de passe sur SSH, ne pas affaiblir les ACL de la clé autorisée.
- Ne pas écrire d'adresse IP, d'identifiant, de mot de passe ou de secret dans un fichier versionné ou un journal.
- Ne pas installer d'outil non approuvé, ne pas télécharger de binaire sans vérification d'intégrité.
- Ne pas pousser directement vers GitLab ou GitHub.

## 6. Vérification et rollback

Vérification minimale : `curl` GET avec authentification -> 200 et JSON de statut ; `curl -X POST /run` -> 403 ; connexion directe au port de la console depuis un autre hôte -> refusée ; `sshd -T` inchangé.

Rollback : arrêter nginx, désactiver la règle 443, restaurer les fichiers sauvegardés. La console et le serveur SSH restent intacts.

## 7. Critères de succès
- [ ] D1–D5 documentées et signées par l'humain.
- [ ] nginx installé avec intégrité vérifiée ; TLS fonctionnel avec le certificat de l'hôte.
- [ ] Authentification effective ; lecture seule prouvée (GET 200 / POST 403).
- [ ] Aucune exposition directe de la console ; SSH inchangé en clé publique uniquement.
- [ ] Runbook, journal et paquet de relais prêts ; aucun secret ni IP.

---
*DISP-H25-006 | FST Team, NRC-CNRC | Décembre 2026 | Mission ouverte, non exécutée.*
