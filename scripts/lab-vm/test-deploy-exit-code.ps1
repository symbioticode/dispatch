# Local-only harness. It extracts the production function from deploy.txt and
# invokes harmless PowerShell child processes. No MSI or remote target is used.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$deployPath = Join-Path $root 'scripts\endpoint-setup\deploy.txt'
$tokens = $null
$errors = $null
$ast = [Management.Automation.Language.Parser]::ParseFile($deployPath,[ref]$tokens,[ref]$errors)
if ($errors.Count) { throw 'deploy.txt syntax is invalid.' }
$functionAst = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Invoke-DispatchProcessAndCaptureExitCode' },$true)
if (-not $functionAst) { throw 'Production exit-code function was not found.' }
Invoke-Expression $functionAst.Extent.Text

$outputRoot = Join-Path (Join-Path $root '_work') 'exit-code-capture-test'
New-Item -ItemType Directory -Path $outputRoot -Force | Out-Null
$results = @()
foreach ($expected in @(0,1641,3010,1603)) {
    $logPath = Join-Path $outputRoot ('exit-{0}.log' -f $expected)
    $arguments = @('-NoProfile','-NonInteractive','-Command',('exit {0}' -f $expected))
    $result = Invoke-DispatchProcessAndCaptureExitCode -FilePath 'powershell.exe' -ArgumentList $arguments -LogPath $logPath
    $results += [pscustomobject]@{ expected = $expected; captured = $result.ExitCode; match = ($result.ExitCode -eq $expected) }
}
if (@($results | Where-Object { -not $_.match }).Count) { throw 'Exit-code capture mismatch.' }
[ordered]@{ status = 'PASS'; remoteAction = $false; msiInvoked = $false; results = $results } | ConvertTo-Json -Depth 5
