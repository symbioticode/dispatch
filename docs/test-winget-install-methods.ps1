# DISPATCH -- winget install method harness (fstupdate.txt Method 0/0.5 + fallback 1-3)
# Purpose: validate the FULL winget repair chain (Method 0 winget-install/
#          asheroto, Method 0.5 Repair-WinGetPackageManager -AllUsers, then
#          the existing fallback Methods 1-3 already shipped in fstupdate.txt)
#          on the machine it runs on. This file is invoked in two ways:
#            1. Directly by an operator on their own dev/test post
#               (dispatch-01/02/03) for DryRun-only validation that the
#               patched functions parse -- never real execution there.
#            2. Staged to a real target (e.g. NRC022762, NRC052228) and
#               executed there via run-winget-method-remote.txt, which
#               PsExec's it onto the target under SYSTEM -- the same
#               execution context fstupdate.txt itself runs under in
#               production (README.txt step 4). This is the intended path
#               for real (non-DryRun) measurements: the harness always runs
#               ON the machine being measured, whether that machine reached
#               it locally or via PsExec staging.
#          Real execution cascades through the chain and stops at first
#          success, exactly like Initialize-Winget in fstupdate.txt, so the
#          harness reports the same diagnostic the production script would
#          produce -- including the case where all 5 methods fail. The
#          machine is identified at runtime (see 'host'/'domain' in the JSON
#          result) rather than assumed.
#
# Safety model:
#   - DISPATCH_WINGET_METHOD_DRY_RUN defaults to 'true'. In DryRun mode the
#     harness extracts all candidate functions from fstupdate.txt via the
#     PowerShell AST, checks they parse, reports the CURRENT winget state on
#     this machine, and logs what WOULD be attempted -- it does not install,
#     uninstall, or repair anything.
#   - Real execution (DISPATCH_WINGET_METHOD_DRY_RUN=false) actually runs the
#     methods and mutates local winget state, so it must never be requested
#     against dispatch-01, dispatch-02, or any other operator dev/test post
#     -- only against a designated measurement target (NRC022762,
#     NRC052228). The harness refuses to real-run unless
#     DISPATCH_WINGET_METHOD_ALLOW_MUTATION=true is also set, as a second
#     explicit confirmation. It does not know or enforce which hostnames are
#     valid targets -- that check belongs to the operator and to
#     run-winget-method-remote.txt's caller, per the mission's interdictions.
#   - This file does not call PsExec itself and has no remote-share logic;
#     staging and remote invocation are handled entirely by
#     run-winget-method-remote.txt, mirroring run-deploy-remote.txt /
#     verify-cisco-remote.txt already used elsewhere in Dispatch.
#
# Usage:
#   Get-Content .\test-winget-install-methods.ps1 -Raw | Invoke-Expression
#   (or) powershell -NoProfile -ExecutionPolicy Bypass -File .\test-winget-install-methods.ps1

$ErrorActionPreference = 'Stop'

$root = if ($env:DISPATCH_ROOT) { $env:DISPATCH_ROOT } else { (Get-Location).Path }
$updatePath = Join-Path $root 'fstupdate.txt'
$dryRun = -not ($env:DISPATCH_WINGET_METHOD_DRY_RUN -match '^(?i:false|0|no)$')
$allowMutation = [bool]($env:DISPATCH_WINGET_METHOD_ALLOW_MUTATION -match '^(?i:true|1|yes)$')
$outputRoot = if ($env:DISPATCH_WINGET_METHOD_OUTPUT) { $env:DISPATCH_WINGET_METHOD_OUTPUT } else { Join-Path (Join-Path $root '_work') 'winget-method-dryrun' }
New-Item -ItemType Directory -Path $outputRoot -Force | Out-Null

if (-not (Test-Path -LiteralPath $updatePath -PathType Leaf)) {
    throw ('fstupdate.txt not found at expected path: {0}. Set DISPATCH_ROOT if running from another directory.' -f $updatePath)
}

if (-not $dryRun -and -not $allowMutation) {
    throw 'DISPATCH_WINGET_METHOD_DRY_RUN=false requires DISPATCH_WINGET_METHOD_ALLOW_MUTATION=true as an explicit second confirmation. Refusing to mutate local winget state without both flags.'
}

# -- Extract candidate functions from fstupdate.txt via AST (never re-typed by hand) --
$tokens = $null
$parseErrors = $null
$ast = [Management.Automation.Language.Parser]::ParseFile($updatePath, [ref]$tokens, [ref]$parseErrors)
if ($parseErrors.Count) {
    throw ('fstupdate.txt failed to parse: {0}' -f (($parseErrors | ForEach-Object { $_.Message }) -join ' | '))
}

$requiredFunctions = @(
    'Update-PathFromRegistry',
    'Test-WingetFunctional',
    'Invoke-PSCommand',
    'Repair-WingetSources',
    'Install-WingetViaAssuredScript',
    'Install-WingetViaWinGetClientModule',
    'Install-WingetViaAppxReregister',
    'Install-WingetViaPSGallery',
    'Install-WingetViaMsixBundle'
)

$foundFunctions = [ordered]@{}
foreach ($name in $requiredFunctions) {
    $functionAst = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name }, $true)
    $foundFunctions[$name] = [bool]$functionAst
    if ($functionAst) {
        # Loading the extracted text via IEX keeps this harness CB-safe and
        # keeps the tested code identical to what ships in fstupdate.txt.
        Invoke-Expression $functionAst.Extent.Text
    }
}

$missing = @($foundFunctions.GetEnumerator() | Where-Object { -not $_.Value } | ForEach-Object Key)
if ($missing.Count) {
    throw ('fstupdate.txt is missing expected function(s): {0}. Apply the Method 0 / Method 0.5 patch before running this harness.' -f ($missing -join ', '))
}

# Minimal Write-Log stub so extracted functions run standalone (production
# fstupdate.txt defines its own; this harness does not redefine its behavior,
# only provides a console-only substitute so the functions are callable).
function Write-Log {
    param([string]$Message, [string]$Level = 'INFO')
    $line = '{0} [{1}] {2}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Level, $Message
    Write-Output $line
    $script:HarnessLog += $line
}
$script:HarnessLog = @()

# -- Baseline: current winget state on THIS machine, before anything runs --
Update-PathFromRegistry
$beforeFunctional = Test-WingetFunctional
$beforeVersion = if ($beforeFunctional) { (& winget --version) } else { $null }

# -- Domain/domain-join info via time-bounded CIM with explicit fallback. A
#    non-responsive CIM/DCOM service made Get-CimInstance hang indefinitely on
#    some hosts (observed during C1 revalidation on NRC023499); bounding the
#    call with -OperationTimeoutSec keeps the harness from ever blocking, and
#    the domain fields simply report $null if the probe fails.
$cimTimeoutSeconds = 5
$domainInfo = $null
try {
    $domainInfo = Get-CimInstance -ClassName Win32_ComputerSystem -OperationTimeoutSec $cimTimeoutSeconds -ErrorAction Stop
} catch {
    $domainInfo = $null
}

$result = [ordered]@{
    schemaVersion = 1
    scope = ('local-only-dryrun-{0}' -f $env:COMPUTERNAME)
    dryRun = $dryRun
    timestamp = (Get-Date).ToUniversalTime().ToString('o')
    host = $env:COMPUTERNAME
    domain = if ($domainInfo) { $domainInfo.Domain } else { $null }
    partOfDomain = if ($domainInfo) { [bool]$domainInfo.PartOfDomain } else { $null }
    identity = [Security.Principal.WindowsIdentity]::GetCurrent().Name
    functionsExtractedFrom = $updatePath
    functionsFound = $foundFunctions
    before = [ordered]@{ functional = $beforeFunctional; version = $beforeVersion }
    methodOrder = @('Method0-winget-install-assured-script', 'Method0.5-Repair-WinGetPackageManager-AllUsers', 'Method1-AppX-reregister', 'Method2-PSGallery-pinned-script', 'Method3-MSIX-GitHub')
    attempted = @()
    after = $null
    methodSucceeded = $null
    allMethodsFailed = $null
    remoteTargetTouched = $false
    notes = @()
}

if ($dryRun) {
    if ($beforeFunctional) {
        $result.notes += 'winget is already functional on this machine; no method needs to run here. This harness still validates that all candidate functions parse and are callable.'
    }
    $result.notes += 'DryRun: no install/repair action was executed. Set DISPATCH_WINGET_METHOD_DRY_RUN=false and DISPATCH_WINGET_METHOD_ALLOW_MUTATION=true on a designated measurement target (never on an operator dev/test post) to exercise the real chain.'
    $result.attempted += [ordered]@{ method = 'Method0-winget-install-assured-script'; action = 'would_attempt'; note = 'Install-Script -Name winget-install -Force; winget-install -Force' }
    $result.attempted += [ordered]@{ method = 'Method0.5-Repair-WinGetPackageManager-AllUsers'; action = 'would_attempt_if_prior_failed'; note = 'Install-Module Microsoft.WinGet.Client; Repair-WinGetPackageManager -AllUsers' }
    $result.attempted += [ordered]@{ method = 'Method1-AppX-reregister'; action = 'would_attempt_if_prior_failed'; note = 'existing fstupdate.txt fallback chain, unchanged by this mission' }
    $result.attempted += [ordered]@{ method = 'Method2-PSGallery-pinned-script'; action = 'would_attempt_if_prior_failed'; note = 'existing fstupdate.txt fallback chain, unchanged by this mission' }
    $result.attempted += [ordered]@{ method = 'Method3-MSIX-GitHub'; action = 'would_attempt_if_prior_failed'; note = 'existing fstupdate.txt fallback chain, unchanged by this mission' }
    $result.after = $result.before
} elseif ($beforeFunctional) {
    # Already functional: do not mutate a working install just to exercise
    # the chain. This is itself a valid, reportable outcome.
    $result.notes += 'winget was already functional before this run; no method was executed to avoid unnecessary mutation.'
    $result.methodSucceeded = 'already-functional-before-run'
    $result.allMethodsFailed = $false
    $result.after = $result.before
} else {
    # Real cascade: Method 0 -> 0.5 -> 1 -> 2 -> 3, stopping at first success.
    # This mirrors Initialize-Winget in fstupdate.txt so the harness reports
    # the same diagnostic the production script would produce.
    $chain = @(
        @{ Name = 'Method0-winget-install-assured-script'; Invoke = { Install-WingetViaAssuredScript } },
        @{ Name = 'Method0.5-Repair-WinGetPackageManager-AllUsers'; Invoke = { Install-WingetViaWinGetClientModule } },
        @{ Name = 'Method1-AppX-reregister'; Invoke = { Install-WingetViaAppxReregister } },
        @{ Name = 'Method2-PSGallery-pinned-script'; Invoke = { Install-WingetViaPSGallery } },
        @{ Name = 'Method3-MSIX-GitHub'; Invoke = { Install-WingetViaMsixBundle } }
    )
    $succeededMethod = $null
    foreach ($step in $chain) {
        $ok = & $step.Invoke
        $result.attempted += [ordered]@{ method = $step.Name; action = 'executed'; succeeded = [bool]$ok }
        if ($ok) { $succeededMethod = $step.Name; break }
    }
    if ($succeededMethod) {
        Repair-WingetSources
        $result.methodSucceeded = $succeededMethod
        $result.allMethodsFailed = $false
    } else {
        $result.methodSucceeded = $null
        $result.allMethodsFailed = $true
        $result.notes += 'All 5 methods (0, 0.5, 1, 2, 3) failed on this machine. This is the CRITICAL diagnostic outcome the mission needs recorded, not a harness error.'
    }
    Update-PathFromRegistry
    $afterFunctional = Test-WingetFunctional
    $afterVersion = if ($afterFunctional) { (& winget --version) } else { $null }
    $result.after = [ordered]@{ functional = $afterFunctional; version = $afterVersion }
}

$resultPath = Join-Path $outputRoot ('winget-method-dryrun-{0}.json' -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
$result | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $resultPath -Encoding UTF8

Write-Output ('WINGET_METHOD_TEST_RESULT={0}' -f $resultPath)
Write-Output ('WINGET_METHOD_TEST_DRY_RUN={0}' -f $dryRun)
$result | ConvertTo-Json -Depth 6
