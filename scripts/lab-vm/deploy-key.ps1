param(
    [Parameter(Mandatory = $true)]
    [string]$PubKey,
    [string]$Target = "132.246.109.233",
    [string]$User = "opencode",
    [string]$Key = "$env:USERPROFILE\.ssh\opencode"
)

$ErrorActionPreference = 'Continue'

$pubText = (Get-Content $PubKey -Raw).Trim()
if (-not $pubText) { Write-Error "Cle publique vide: $PubKey"; exit 1 }
$parts = $pubText -split '\s+'
if ($parts.Count -lt 2) { Write-Error "Format de cle publique invalide: $PubKey"; exit 1 }
$keyBody = $parts[1]
$alg = $parts[0]
$tag = if ($parts.Count -ge 3) { $parts[2] } else { 'custom-key' }
$safeTag = $tag -replace '[^a-zA-Z0-9_.-]', '_'

$appender = @"
`$ErrorActionPreference = 'Continue'
`$f = 'C:\ProgramData\ssh\opencode_authorized_keys'
`$line = '$pubText'
`$keyBody = '$keyBody'
`$current = Get-Content `$f -Raw
if (`$current -match [regex]::Escape(`$keyBody)) {
  Write-Output '$safeTag deja present aucune modification'
} else {
  & icacls `$f /grant 'SYSTEM:(M)' | Out-Null
  Add-Content `$f -Value (`$line) -Encoding Ascii
  & icacls `$f /inheritance:r /grant:r 'SYSTEM:(R)' 'BUILTIN\Administrators:(R)' | Out-Null
  Write-Output '$safeTag AJOUTE + ACL restauree'
}
Write-Output '--- authorized_keys ---'
Get-Content `$f
"@

$appenderTmp = Join-Path $env:TEMP "lab_vm_append_$safeTag.ps1"
Set-Content -Path $appenderTmp -Encoding Ascii -Value $appender

$runner = @"
`$ErrorActionPreference = 'Continue'
`$t = 'DispatchKeyAdd'
`$act = 'powershell -NoProfile -ExecutionPolicy Bypass -File C:\Users\opencode\lab_vm_append.ps1'
& schtasks /Delete /TN `$t /F 2>&1 | Out-Null
& schtasks /Create /TN `$t /TR `$act /SC ONCE /ST ((Get-Date).AddMinutes(2).ToString('HH:mm')) /RL HIGHEST /RU SYSTEM /F 2>&1
& schtasks /Run /TN `$t 2>&1
Start-Sleep -Seconds 10
Write-Output '--- etat tache ---'
& schtasks /Query /TN `$t /FO LIST /V 2>&1 | Select-String 'Last Result|Run As User'
& schtasks /Delete /TN `$t /F 2>&1 | Out-Null
"@

$runnerTmp = Join-Path $env:TEMP "lab_vm_run_key_$safeTag.ps1"
Set-Content -Path $runnerTmp -Encoding Ascii -Value $runner

scp -o BatchMode=yes -o StrictHostKeyChecking=no -i $Key $appenderTmp "${User}@${Target}:C:/Users/opencode/lab_vm_append.ps1" | Out-Null
scp -o BatchMode=yes -o StrictHostKeyChecking=no -i $Key $runnerTmp "${User}@${Target}:C:/Users/opencode/lab_vm_run_key.ps1" | Out-Null

ssh -o BatchMode=yes -o StrictHostKeyChecking=no -o ConnectTimeout=15 -i $Key "${User}@${Target}" "powershell -NoProfile -ExecutionPolicy Bypass -File C:\Users\opencode\lab_vm_run_key.ps1"

Remove-Item $appenderTmp, $runnerTmp -ErrorAction SilentlyContinue