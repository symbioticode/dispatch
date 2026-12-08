# Draft — mise a jour de la page KBM+ office `dispatch/DISPATCH.md`

> **Draft non publie.** La VM KBM+ est hors service et le site
> Le site KBM office (corpus `office/dispatch`) est injoignable (TCP/80 refuse).
> Ce document prepare le contenu a appliquer sur la source canonique
> `kbm-office dispatch/DISPATCH.md` quand le relais sera disponible. Aucune page
> n'a ete modifiee ni regeneree (phases 5-6-7 de `kbm-autorefresh` non executees).

## Etat avant cette mise a jour (observe localement)

- Page KBM office : `KB-OFFICE-DISPATCH`, `project: DISPATCH`, `status: ACTIF`,
  date 2026-09-01, contenu arrete au 2026-09-04.
- Elle decrit encore `server.txt` sur `:8080`, phases 0/1 terminees, phase 2 en
  cours, pilote Cisco reel et D-SIG 95.
- `PROGRESSION.md` (copie `kbm-shared` locale) : migration KBM 2.0 en cours,
  lot 3 a faire, publication semantique bloquee par identite read-only,
  corpus OFFICE partiel (3/40), D-SIG 59 `CORPUS_NOT_SYNCHRONIZED`.
- Aucun fichier `JOUR-N/` trouve dans les copies locales.

## Contenu propose (ajouts)

### Console DISPATCH-25H2 — branche operationnelle

DISPATCH-25H2 est une console web legere, **independante du serveur DISPATCH
historique** (`server.txt`, port 8080). Elle utilise son propre `HttpListener`
en boucle (`http://localhost:<port>/`), une file de jobs locale, et des scripts
PowerShell `.txt` charges par IEX. Elle s'installe dans `scripts\zone25h2\` et
demarre depuis le poste operateur du palier concerne ; aucune publication
externe, aucun service, aucun media servi par la console.

- Port par defaut 8081 ; sur `NRC063774` il etait occupe par l'agent McAfee,
  d'ou l'usage de `DISPATCH_H25_PORT=18092` (voir OBS-004).
- Domaines filtrables via `DISPATCH_H25_DOMAINS` ; le catalogue
  `zone2-machines.csv` contient 83 machines (CORP 33, DSNRCCA 37, RES 13).
- Actions : Check et Status en lecture seule ; Free disk space, Upgrade 25H2 et
  Finalize restent hors mission tant qu'une autorisation distincte n'est pas
  donnee. Upgrade reel exige un media approuve avec SHA-256 et
  `DISPATCH_H25_ALLOW_UPGRADE=true`.
- Garde-fous verifies : confirmation litterale `CLEANUP:<n>` / `UPGRADE:<n>`,
  hotes operateur et VM exclues jamais cibles, upgrade refuse en simulation,
  export CSV avec colonnes Status et Action.

### Baselines a deux axes — rappel

Une observation appartient a une paire **position de l'operateur / position de la
cible**. Les paliers `res.nrc.gc.ca` et `corp.nrc.gc.ca` restent `Pending`. Une
capture du 2026-12-08 porte sur `NRC063774` (operateur `ds.nrc.ca`) vers
`NRC-023015` (cible `ds.nrc.ca`) : FullLanguage, IEX, HttpListener loopback,
PsExec sous SYSTEM, Check/Status/dry-run en lecture seule. Apres la session,
l'operateur a declare un changement vers une position `WORKGROUP` ; cette
derniere position doit etre re-sondee avant toute généralisation.

### Media 25H2 retenu

- **MSU KB5054156** : enablement package 24H2 -> 25H2 pour Windows 11 Enterprise,
  x64, 170 885 octets, signature Microsoft, SHA-256
  `92EDDA7EEAA19B60D15CCDF777556BF0662EE9FEA1DCC9AEC281FCF12068044C`.
- Prerequis : KB5064081 / build 26100.5074 ou superieur — satisfait par la
  cible observee en build 26100.6899.
- L'ISO consumer 25H2 (7,2 Go, `CLIENT_CONSUMER en-us`) et l'ISO 24H2 du Bureau
  ne sont pas adaptes a des cibles Enterprise deja en 24H2.

### Resultat du premier pilotage (2026-12-08)

- Cible unique `NRC-023015` : Status reussi (`REBOOT_PENDING`, build 26100.6899,
  23,8 GB libres, reboot en attente) ; Check ingere apres correction du runner
  (`NOT_READY`, disque insuffisant) ; dry-run 25H2 `BLOCKED` :
  espace libre < 40 GB, reboot en attente, media non pré-stage sur la cible.
- Aucune mutation de cible, aucun upgrade reel, aucun reboot effectue.
- Harnais local 10/10 PASS ; nouvelle observation de securite OBS-004.

## Avertissement a conserver dans la page

Cette synthese est une vue de connaissance. Le code, la configuration, les
rapports de mission et l'historique restent dans le depot GitLab
`gitlabc.nrc-cnrc.gc.ca/fst/dispatch.git`. Aucune mise a jour KBM+ ne doit etre
presentee comme publiee tant que la VM et le pipeline de regeneration ne sont pas
verifies.

---
*Draft prepare 2026-12-08 | non publie | FST Team, NRC-CNRC*
