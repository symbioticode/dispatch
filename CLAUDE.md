# Dispatch — Instructions Claude Code

## Règles absolues
- Modèle : claude-sonnet-4-6 — JAMAIS Opus
- Ground Truth or Silence : vérifier avant d'affirmer
- Tout script PS livré en .txt (jamais .ps1) — modèle d'exécution CB-safe
- Aucun paquet externe non éprouvé — PS natif uniquement
- Commiter après chaque livrable validé + git push immédiat
- Hostnames toujours, jamais les IPs dans le code commité

## Contexte du projet
Dispatch déploie des apps Windows (MSIX, Win32) sur des endpoints NRC
via un pipeline PS .txt | IEX, safe pour Carbon Black et CLM.
Réseau cible : Legacy (ds.nrc.ca).
Logique codée pour CORP (CB + CLM actifs) même si Legacy est plus permissif —
migration sans douleur : ce qui fonctionne sur CORP fonctionne sur Legacy.

## Architecture
- Opérateur : netpulse-vm (Ubuntu, hors domaine) — Claude Code tourne ici
- Cible Phase 0 : VM Win11 Proxmox (domaine ds.nrc.ca)
- Cible Phase 1+ : poste FST Windows (domaine, CB potentiellement actif)
- GitLab : gitlabc.nrc-cnrc.gc.ca/fst/dispatch.git (source de vérité)
- SMB cache : /srv/dispatch-cache/ sur netpulse-vm (logiciels exotiques)

## Modèle d'exécution CB-safe
- Scripts PS dans des .txt
- Entrée : Get-Content 'fichier.txt' -Raw | Invoke-Expression
- Pas de .ps1, pas de .exe, pas de binaires compilés
- HTTPListener chargé en mémoire via IEX, pas de service enregistré
- SSH tunnel (ssh.exe natif Win10/11) pour proxifier l'UI

## Principes retenus (IA_Mindsets)
- #2 MWE First : un script, une machine, un app — avant tout dashboard
- #3 One Fact Per Step : valider IEX → HTTPListener → SSH tunnel séquentiellement
- #17 Validate Before Automate : tester manuellement avant d'écrire le script
- #18 Debt Visibility : chaque workaround CB/GPO → OBS-NNN dans SECURITY_OBSERVATIONS.md

## Fin de session (obligatoire)
1. Mettre à jour `JOURNAL.md` :
   - Résultats concrets de la session (VMs, scripts, décisions)
   - Prochaine étape claire
2. Exécuter `bash deploy.sh` depuis `~/dispatch/` :
   ```bash
   cd ~/dispatch && bash deploy.sh -m "dispatch: <description courte>"
   ```
   Le script gère stage → commit → rebase → push en un seul appel.
3. Confirmer à Andrei :
   - Hash du commit
   - `git push OK`
   - Résumé RTK : `rtk gain` (économies tokens de la session)
