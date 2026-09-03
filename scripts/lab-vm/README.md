# Outils de la VM de laboratoire

Les scripts historiques `inspect.ps1`, `verify.ps1`, `deploy-key.ps1` et
`install-bootstrap.ps1` sont exécutés depuis le poste FST pour administrer la VM à
distance.

Sur `dispatch-01`, les contrôles locaux CB-safe sont :

```powershell
Set-Location C:\TEMP\dispatch
$env:DISPATCH_ROOT = (Get-Location).Path
Get-Content .\scripts\lab-vm\inspect-local.txt -Raw | Invoke-Expression
Get-Content .\scripts\lab-vm\verify-local.txt -Raw | Invoke-Expression
```

- `inspect-local.txt` ne modifie pas la machine et produit du JSON sans secret.
- `verify-local.txt` compare l'état au fixture
  `fixtures\lab-vm\dispatch-01.expected.json`.
- `BASELINE.md` décrit les attentes, les écarts connus et le canal de relais.

Exécuter ces commandes depuis la racine du projet. La variable `DISPATCH_ROOT` permet
également une exécution depuis un autre répertoire.

