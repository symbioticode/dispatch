param(
    [string]$Target = "132.246.109.233",
    [string]$User = "opencode",
    [string]$Key = "$env:USERPROFILE\.ssh\opencode"
)

$ErrorActionPreference = 'Continue'

$tmp = Join-Path $env:TEMP "lab_vm_verify.ps1"
$remote = @'
$ErrorActionPreference = 'Continue'
$env:Path = [Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User')
Write-Output ('codex=' + (& codex --version 2>&1))
$c = Get-Command codex.cmd -ErrorAction SilentlyContinue
if ($c) { Write-Output ('which=' + $c.Source) } else { Write-Output 'which=non trouve' }
$authJson = Test-Path ($env:USERPROFILE + '\.codex\auth.json')
Write-Output ('auth-json=' + $authJson)
Write-Output ('OPENAI_API_KEY=' + [bool]$env:OPENAI_API_KEY)
if ($authJson -or $env:OPENAI_API_KEY) {
  Write-Output 'STATUT=AUTHETE (pret a utiliser)'
} else {
  Write-Output 'STATUT=EN ATTENTE cle (codex installe mais non authentifie)'
}
'@
Set-Content -Path $tmp -Encoding Ascii -Value $remote

scp -o BatchMode=yes -o StrictHostKeyChecking=no -i $Key $tmp "${User}@${Target}:C:/Users/opencode/lab_vm_verify.ps1" | Out-Null
ssh -o BatchMode=yes -o StrictHostKeyChecking=no -o ConnectTimeout=15 -i $Key "${User}@${Target}" "powershell -NoProfile -ExecutionPolicy Bypass -File C:\Users\opencode\lab_vm_verify.ps1"
Remove-Item $tmp -ErrorAction SilentlyContinue