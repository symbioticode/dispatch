# Baseline hors domaine — dispatch-01

Dernière vérification locale : 2026-09-03 13:46 EDT  
Portée : Proxmox VM 107, poste de développement Dispatch hors domaine.

## État de référence

| Élément | Valeur attendue | État observé |
|---|---|---|
| Hôte | `NRC0` | Conforme |
| OS | Windows 11 Enterprise, x64 | Conforme, build 22631 |
| Identité | compte local `NRC0\opencode`, activé et administrateur | Conforme |
| Domaine | hors domaine, `WORKGROUP` | Conforme |
| Réseau lab | IPv4 `132.246.109.233/24` | Conforme |
| Node.js | version majeure 24 | Conforme, `v24.19.0` |
| npm | présent | Conforme, `11.17.0` |
| Codex | `@openai/codex`, commande dans `%APPDATA%\npm\codex.cmd` | Conforme, `0.153.0` |
| Git | présent dans le `PATH` | Conforme, `2.55.0.windows.3` |
| Serveur SSH | `C:\Program Files\OpenSSH\sshd.exe`, service actif et automatique | Conforme |
| Authentification SSH | clé publique activée, mot de passe désactivé | Conforme |
| Clés autorisées | `C:\ProgramData\ssh\opencode_authorized_keys` | Conforme |
| ACL du fichier de clés | héritage désactivé; lecture seulement pour `SYSTEM` et `Administrators` | Conforme |
| Pare-feu SSH | règle `OpenSSH-Server-In-TCP` active | Conforme |
| Copie de travail | `C:\TEMP\dispatch`, sans `.git` | Conforme |
| Relais documentaire | `C:\TEMP\kbm-outbound` et `C:\TEMP\kbm-inbound` | Conforme |

## Modèle d'accès

- Le poste FST initie les connexions vers `dispatch-01` au moyen d'une clé publique autorisée.
- `dispatch-01` ne se connecte pas directement à KBM+ et ne clone/pousse pas directement vers GitLab.
- Les requêtes destinées à KBM+, GitLab ou au poste FST sont déposées dans `C:\TEMP\kbm-outbound`.
- Les réponses du relais sont reçues dans `C:\TEMP\kbm-inbound`.
- Les secrets temporaires reçus, notamment `pat.txt`, ne doivent jamais être journalisés ni incorporés à la copie Dispatch; ils sont supprimés après utilisation.

## Vérification reproductible

Depuis la racine `C:\TEMP\dispatch`, dans Windows PowerShell 5.1 ou PowerShell 7 :

```powershell
$env:DISPATCH_ROOT = (Get-Location).Path
Get-Content .\scripts\lab-vm\inspect-local.txt -Raw | Invoke-Expression
Get-Content .\scripts\lab-vm\verify-local.txt -Raw | Invoke-Expression
```

Le premier script retourne un état JSON sans secret. Le second compare cet état à
`fixtures\lab-vm\dispatch-01.expected.json`, affiche une ligne par contrôle et retourne
un code non nul si un contrôle obligatoire échoue.

Après une installation d'outil, le script reconstruit le `PATH` depuis les valeurs
Machine et User afin de ne pas dépendre de l'environnement hérité par une session déjà
ouverte.

## Procédure de reprise

1. Exécuter les deux commandes de vérification ci-dessus.
2. Corriger chaque ligne `FAIL` sans affaiblir SSH ni les ACL.
3. Relancer jusqu'à obtenir `BASELINE=PASS`.
4. Vérifier que les fichiers attendus du relais ne contiennent aucun secret avant de
   préparer une publication ou un patch.
5. Déposer les changements validés avec leur message de commit proposé dans
   `C:\TEMP\kbm-outbound\gitlab_commit`.

## Limites de cette observation

- Aucun accès KBM+ n'a été affirmé : seules les boîtes locales du relais ont été vérifiées.
- Aucun état GitLab n'a été affirmé : la copie locale ne contient pas `.git`.
- L'accès GitHub doit passer par le relais selon le brief actif; il n'a pas été testé directement.
