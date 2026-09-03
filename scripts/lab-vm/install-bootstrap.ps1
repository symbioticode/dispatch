param(
    [string]$Target = "132.246.109.233",
    [string]$User = "opencode",
    [string]$Key = "$env:USERPROFILE\.ssh\opencode",
    [switch]$Purge
)

$ErrorActionPreference = 'Continue'

$tmp = Join-Path $env:TEMP "lab_vm_install.ps1"
$remote = @'
$ErrorActionPreference = 'Continue'
$env:Path = [Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User')

if (-not (Test-Path 'C:\Program Files\nodejs\node.exe')) {
  Write-Output '>>> Node.js absent — installation via winget (LTS)'
  winget install --id OpenJS.NodeJS.LTS --silent --accept-package-agreements --accept-source-agreements --disable-interactivity
  $env:Path = [Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User')
} else {
  Write-Output '>>> Node.js deja present'
}
Write-Output ('node=' + (& node -v 2>&1))
Write-Output ('npm=' + (& npm -v 2>&1))
'@
Set-Content -Path $tmp -Encoding Ascii -Value $remote
scp -o BatchMode=yes -o StrictHostKeyChecking=no -i $Key $tmp "${User}@${Target}:C:/Users/opencode/lab_vm_install_node.ps1" | Out-Null
ssh -o BatchMode=yes -o StrictHostKeyChecking=no -o ConnectTimeout=15 -i $Key "${User}@${Target}" "powershell -NoProfile -ExecutionPolicy Bypass -File C:\Users\opencode\lab_vm_install_node.ps1"
Remove-Item $tmp -ErrorAction SilentlyContinue

$tmp2 = Join-Path $env:TEMP "lab_vm_codex.ps1"
$remote2 = @'
$ErrorActionPreference = 'Continue'
$env:Path = [Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User')
if ($env:PURGE_LABVM -eq '1') {
  Write-Output '>>> PURGE: desinstallation du paquet codex'
  npm uninstall -g @openai/codex 2>&1
} else {
  Write-Output '>>> Installation / mise a jour Codex (npm global)'
  npm install -g @openai/codex 2>&1
}
Write-Output '>>> Verification'
Write-Output ('codex=' + (& codex --version 2>&1))
Write-Output ('which=' + ((Get-Command codex.cmd -ErrorAction SilentlyContinue).Source))
'@
Set-Content -Path $tmp2 -Encoding Ascii -Value $remote2
scp -o BatchMode=yes -o StrictHostKeyChecking=no -i $Key $tmp2 "${User}@${Target}:C:/Users/opencode/lab_vm_codex.ps1" | Out-Null

if ($Purge) {
  ssh -o BatchMode=yes -o StrictHostKeyChecking=no -i $Key "${User}@${Target}" "powershell -NoProfile -ExecutionPolicy Bypass -Command `"`$env:PURGE_LABVM='1'; powershell -NoProfile -ExecutionPolicy Bypass -File C:\Users\opencode\lab_vm_codex.ps1`""
} else {
  ssh -o BatchMode=yes -o StrictHostKeyChecking=no -i $Key "${User}@${Target}" "powershell -NoProfile -ExecutionPolicy Bypass -File C:\Users\opencode\lab_vm_codex.ps1"
}
Remove-Item $tmp2 -ErrorAction SilentlyContinue