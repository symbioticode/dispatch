param(
    [string]$Target = "132.246.109.233",
    [string]$User = "opencode",
    [string]$Key = "$env:USERPROFILE\.ssh\opencode"
)

$ErrorActionPreference = 'Continue'

$tmp = Join-Path $env:TEMP "lab_vm_inspect.ps1"
$remote = @'
$ErrorActionPreference = 'SilentlyContinue'
Write-Output ('OS=' + (Get-CimInstance Win32_OperatingSystem).Caption)
Write-Output ('ARCH=' + (Get-CimInstance Win32_OperatingSystem).OSArchitecture)
Write-Output ('USER=' + $env:USERNAME + '@' + $env:USERDOMAIN)
Write-Output ('HOST=' + $env:COMPUTERNAME)
Write-Output ('NODE=' + (& node -v 2>$null))
Write-Output ('NPM=' + (& npm -v 2>$null))
Write-Output ('CODEX=' + (& codex --version 2>$null))
$dotnet = Get-Command dotnet -ErrorAction SilentlyContinue
if ($dotnet) { Write-Output ('DOTNET=' + ((& dotnet --list-sdks) -join ';')) } else { Write-Output 'DOTNET=none' }
$rust = Get-Command cargo -ErrorAction SilentlyContinue
if ($rust) { Write-Output ('CARGO=' + (& cargo --version 2>$null)) } else { Write-Output 'CARGO=none' }
Write-Output ('WINGET=' + [bool](Get-Command winget -ErrorAction SilentlyContinue))
Write-Output ('OPENAI_API_KEY_SET=' + [bool]$env:OPENAI_API_KEY)
Write-Output ('CODEX_AUTH=' + (Test-Path ($env:USERPROFILE + '\.codex\auth.json')))
'@
Set-Content -Path $tmp -Encoding Ascii -Value $remote

scp -o BatchMode=yes -o StrictHostKeyChecking=no -i $Key $tmp "${User}@${Target}:C:/Users/opencode/lab_vm_inspect.ps1" | Out-Null
ssh -o BatchMode=yes -o StrictHostKeyChecking=no -o ConnectTimeout=15 -i $Key "${User}@${Target}" "powershell -NoProfile -ExecutionPolicy Bypass -File C:\Users\opencode\lab_vm_inspect.ps1"
Remove-Item $tmp -ErrorAction SilentlyContinue