# MISSION — DISP-H25-005 — Serveur OpenSSH et clé publique autorisée pour le tunnel de la console

## 0. Métadonnées
Mission ID : DISP-H25-005
Projet : Dispatch — FST Team, NRC-CNRC
Statut : ACTIF
Dépendance : DISP-H25-001 (console DISPATCH-25H2 active sur `NRC063774`, port 18092)
Source de vérité : GitLabC `fst/dispatch` (main). Publication via le relais uniquement.

## 1. Contexte observé

- La console `http://localhost:18092/` écoute uniquement en boucle sur `NRC063774`.
- Le motif d'accès retenu est le tunnel SSH (`ssh -L 18092:localhost:18092 <compte>@NRC063774.ds.nrc.ca`), pas une exposition HTTPS nginx.
- Sur `NRC063774` : service `sshd` présent, `Stopped`, `StartType=Manual`, binaire `C:\WINDOWS\System32\OpenSSH\sshd.exe`.
- Règle pare-feu `OpenSSH-Server-In-TCP` : `Enabled=True`, `Inbound`, `Allow`.
- `C:\ProgramData\ssh\` existe mais ne contient ni `sshd_config` ni clé autorisée.
- Le compte possède `C:\Users\admin.andre.dingarea\.ssh\authorized_keys` contenant une clé `audit-` (empreinte `SHA256:duUNU2ix/cxRmC1OegMC6j2upEcJbvu2uluni2MdvG8`) qui ne correspond à aucune des clés publiques du dossier `.ssh`.
- Aucune publication externe, aucun changement de mot de passe, aucune ouverture de port autre que 22 n'est recherchée.

## 2. Objectifs

- [O1] Écrire `C:\ProgramData\ssh\sshd_config` minimal : `PubkeyAuthentication yes`, `PasswordAuthentication no`, `PermitEmptyPasswords no`, `PermitRootLogin no`, `AuthorizedKeysFile __PROGRAMDATA__/ssh/opencode_authorized_keys`, sous-système sftp standard. Aucun `Match` qui réactiverait le mot de passe.
- [O2] Installer dans `C:\ProgramData\ssh\opencode_authorized_keys` **la ou les clés publiques explicitement désignées par l'utilisateur**. Ne pas deviner. Ne jamais y écrire de clé privée.
- [O3] Durcir l'ACL : héritage désactivé, lecture seulement pour `SYSTEM` et `BUILTIN\Administrators`, comme dans le précédent `BASELINE.md`.
- [O4] Démarrer le service et le passer en `Automatic` ; vérifier la règle pare-feu existante sans en créer une nouvelle.
- [O5] Vérifier la configuration effective (`sshd -T`) : pubkey=yes, password=no, empty=no ; vérifier le service et le port 22 en écoute ; consigner les empreintes des clés autorisées (pas les clés privées).
- [O6] Fournir la commande de tunnel au technicien et documenter le rollback.

## 3. Procédure

### Partie A — Préparation
A1. Sauvegarder tout fichier existant avant écriture ; ne rien écraser silencieusement.
A2. Produire le fichier de configuration en ASCII, sans BOM.
A3. Écrire les clés publiques retenues, une par ligne, avec commentaire ; contrôler l'empreinte par `ssh-keygen -lf`.

### Partie B — Durcissement et démarrage
B1. Appliquer l'ACL avant de lancer le service : `icacls /inheritance:r`, puis lecture seule `SYSTEM:(R)` et `BUILTIN\Administrators:(R)`.
B2. `Set-Service sshd -StartupType Automatic` puis `Start-Service sshd`.
B3. `sshd -T` doit confirmer `passwordauthentication no` et `pubkeyauthentication yes`. Si une valeur diffère, s'arrêter et corriger la source.

### Partie C — Vérification
C1. `Get-NetTCPConnection -LocalPort 22` : état `Listen`.
C2. `Test-NetConnection -ComputerName NRC063774.ds.nrc.ca -Port 22` depuis un autre hôte si disponible ; sinon le noter comme non testé.
C3. Aucune tentative d'authentification avec mot de passe. Aucune clé privée copiée dans le dépôt.

### Partie D — Documentation
D1. Entrée `JOURNAL.md`, rapport de vérification, paquet de relais `kbm-outbound\gitlab_commit\h25_openssh_tunnel`. Aucun push direct.

## 4. Interdictions
- Ne pas activer `PasswordAuthentication`, ne pas autoriser de compte sans clé.
- Ne pas affaiblir les ACL, ne pas désactiver le pare-feu, ne pas modifier la console.
- Ne pas exposer la console sur le réseau (pas de nginx, pas d'écoute sur toutes les interfaces, pas d'URLACL).
- Ne pas écrire d'adresse IP, d'identifiant ou de secret dans un fichier ou un journal.
- Ne pas publier directement vers GitLab/GitHub.

## 5. Critères de succès
- [ ] `sshd -T` : pubkey=yes, password=no, empty=no.
- [ ] Clé publique désignée installée, empreinte vérifiée, ACL verrouillée.
- [ ] Service `Automatic` et actif, port 22 en écoute, règle pare-feu inchangée et active.
- [ ] Commande de tunnel fournie et test de connectivité effectué ou explicitement marqué non testé.
- [ ] Paquet de relais prêt, aucun secret, aucune IP.

## 6. Rollback
`Stop-Service sshd`, `Set-Service sshd -StartupType Manual`, restaurer les fichiers sauvegardés, supprimer la clé autorisée ajoutée. La console reste intacte dans tous les cas.

---
*DISP-H25-005 | FST Team, NRC-CNRC | Décembre 2026*
