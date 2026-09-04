# Test de développement local du MWE server.txt.
# Ce harnais utilise un job uniquement pour tester; il ne fait pas partie du modèle
# d'exécution cible de Dispatch.

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$server = Join-Path $root 'server.txt'
$port = 18080
$job = Start-Job -ScriptBlock {
    param($ServerPath, $Port)
    $env:DISPATCH_PORT = [string]$Port
    $env:DISPATCH_MAX_REQUESTS = '3'
    Get-Content -LiteralPath $ServerPath -Raw | Invoke-Expression
} -ArgumentList $server,$port

try {
    $ready = $false
    foreach ($attempt in 1..40) {
        try {
            $health = Invoke-RestMethod -Uri "http://localhost:$port/health" -TimeoutSec 1
            $ready = $true
            break
        } catch {
            Start-Sleep -Milliseconds 100
        }
    }
    if (-not $ready) { throw 'HTTPListener non disponible dans le délai attendu.' }
    if ($health.status -ne 'ok' -or $health.service -ne 'dispatch' -or $health.phase -ne 0) {
        throw 'Réponse /health invalide.'
    }
    $rootResponse = Invoke-WebRequest -UseBasicParsing -Uri "http://localhost:$port/"
    if ($rootResponse.StatusCode -ne 200 -or $rootResponse.Content -notmatch '<h1>Dispatch</h1>') {
        throw 'Réponse / invalide.'
    }
    try {
        Invoke-WebRequest -UseBasicParsing -Uri "http://localhost:$port/missing" -ErrorAction Stop | Out-Null
        throw 'La route inconnue aurait dû retourner HTTP 404.'
    } catch {
        if ($_.Exception.Response.StatusCode.value__ -ne 404) { throw }
    }
    Wait-Job -Job $job -Timeout 5 | Out-Null
    Write-Output 'HTTP_MWE=PASS'
} finally {
    Stop-Job -Job $job -ErrorAction SilentlyContinue
    Receive-Job -Job $job -ErrorAction SilentlyContinue
    Remove-Job -Job $job -Force -ErrorAction SilentlyContinue
}

