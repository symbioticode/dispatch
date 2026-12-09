# Local-only simulation harness for the DISPATCH-25H2 console.
# Never contacts a target: DISPATCH_H25_SIMULATE=true.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\admin.andre.dingarea\dispatch'
$base = 'http://localhost:18092'
$launcher = Join-Path $root '_work\console-web\launch-h25.ps1'
$outLog = Join-Path $root '_work\console-web\console-test.out.log'
$errLog = Join-Path $root '_work\console-web\console-test.err.log'
$csv = Join-Path $root 'scripts\zone25h2\zone2-machines.csv'
$failures = @()
$beforeJobs = @(Get-ChildItem -LiteralPath (Join-Path $root '_work\h25\jobs') -Directory -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name)

function Assert-H25 {
    param([string]$Name, [bool]$Condition, [string]$Evidence)
    if ($Condition) { 'PASS  ' + $Name + '  | ' + $Evidence }
    else { 'FAIL  ' + $Name + '  | ' + $Evidence; $script:failures += $Name }
}

function Post-H25 {
    param([string]$Path, [hashtable]$Body)
    $json = $Body | ConvertTo-Json -Compress -Depth 5
    try {
        $r = Invoke-WebRequest -Uri ($base + $Path) -Method Post -Body $json -ContentType 'application/json' -UseBasicParsing -TimeoutSec 30
        return @{ code = [int]$r.StatusCode; body = $r.Content }
    } catch {
        $resp = $_.Exception.Response
        $text = [string]$_.ErrorDetails.Message
        if (-not $text -and $null -ne $resp) { $text = [string]$resp.StatusDescription }
        if ($null -ne $resp) { return @{ code = [int]$resp.StatusCode; body = $text } }
        return @{ code = 0; body = $_.Exception.Message }
    }
}

$expectedRows = @(Import-Csv -LiteralPath $csv | Where-Object { $_.Domain -eq 'DSNRCCA' }).Count
$proc = Start-Process -FilePath 'powershell.exe' -ArgumentList @('-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', $launcher) -PassThru -RedirectStandardOutput $outLog -RedirectStandardError $errLog -WindowStyle Hidden
try {
    $health = $null
    for ($i = 0; $i -lt 80; $i++) {
        try { $h = Invoke-RestMethod -Uri ($base + '/health') -TimeoutSec 3; if ($h.status -eq 'ok') { $health = $h; break } } catch { }
        Start-Sleep -Milliseconds 250
    }
    if ($null -eq $health) { throw 'Console did not become healthy on port 18092 (see ' + $errLog + ')' }
    Assert-H25 'health.version' ($health.version -eq '0.1.0') ('version=' + $health.version)
    Assert-H25 'health.simulate' ($health.simulate -eq $true) ('simulate=' + $health.simulate)

    $m0 = Invoke-RestMethod -Uri ($base + '/machines') -TimeoutSec 10
    $rows = @($m0.machines)
    Assert-H25 'machines.count' ($rows.Count -eq $expectedRows) ('loaded=' + $rows.Count + ' expected(DSNRCCA)=' + $expectedRows)

    $names = @($rows | ForEach-Object { $_.name })
    $r = Post-H25 '/run' @{ action = 'triage'; names = $names; dryRun = $true; confirmation = ''; fullTriage = $false; userTemp = $false }
    Assert-H25 'check-all.accepted' ($r.code -eq 202) ('http=' + $r.code + ' body=' + $r.body)
    $queued = 0
    $skippedInitial = 0
    if ($r.code -eq 202) {
        $b = ConvertFrom-Json $r.body
        $queued = @($b.queued).Count
        $skippedInitial = @($b.skipped).Count
    }
    Assert-H25 'check-all.queued' ($queued -eq ($rows.Count - $skippedInitial)) ('queued=' + $queued + ' of ' + $rows.Count + ', expected skipped=' + $skippedInitial + ' (operator host)')

    $done = $false
    for ($i = 0; $i -lt 240; $i++) {
        $ms = Invoke-RestMethod -Uri ($base + '/machines') -TimeoutSec 10
        if ([int]$ms.running -eq 0 -and [int]$ms.queued -eq 0) { $done = $true; break }
        Start-Sleep -Milliseconds 500
    }
    Assert-H25 'check-all.completed' $done ('running=' + $ms.running + ' queued=' + $ms.queued)
    # The simulation intentionally injects unreachable/access_denied results for ~20% of hosts.
    # A server error is a runner_error / psexec_failed, or a non-empty runner stderr log.
    $badKinds = @()
    Get-ChildItem -LiteralPath (Join-Path $root '_work\h25\jobs') -Recurse -Filter 'result.json' | ForEach-Object {
        if ($beforeJobs -contains $_.Directory.Name) { return }
        $j = Get-Content -LiteralPath $_.FullName -Raw | ConvertFrom-Json
        if ($j.errorKind -in @('runner_error', 'psexec_failed')) { $badKinds += $_.Directory.Name + ':' + $j.errorKind }
    }
    $stderrWithContent = @(Get-ChildItem -LiteralPath (Join-Path $root '_work\h25\jobs') -Recurse -Filter '*.err' | Where-Object { $_.Length -gt 0 -and $beforeJobs -notcontains $_.Directory.Name })
    Assert-H25 'check-all.no-server-error' ($badKinds.Count -eq 0 -and $stderrWithContent.Count -eq 0) ('runner_errors=' + ($badKinds -join ',') + ' stderr_nonempty=' + $stderrWithContent.Count + ' simulated_target_failures=' + @($ms.machines | Where-Object { $_.state -eq 'failed' }).Count)

    $r2 = Post-H25 '/run' @{ action = 'cleanup'; names = @($names[0]); dryRun = $false; confirmation = '' }
    Assert-H25 'guard.cleanup-confirmation' ($r2.code -eq 400 -and $r2.body -match 'Confirmation required: type CLEANUP:1') ('http=' + $r2.code + ' body=' + $r2.body)

    $r3 = Post-H25 '/run' @{ action = 'upgrade'; names = @($names[0]); dryRun = $false; confirmation = 'UPGRADE:1' }
    Assert-H25 'guard.upgrade-refused-in-simulation' ($r3.code -eq 400 -and $r3.body -match 'Real upgrade is disabled|Refusing real upgrade in simulation') ('http=' + $r3.code + ' body=' + $r3.body)

    $r4 = Post-H25 '/run' @{ action = 'triage'; names = @('NRC023499', 'MIS300SYNVM02'); dryRun = $true; confirmation = '' }
    $b4 = if ($r4.code -eq 202) { ConvertFrom-Json $r4.body } else { $null }
    $skipped = if ($null -ne $b4) { @($b4.skipped) } else { @() }
    $q4 = if ($null -ne $b4) { @($b4.queued).Count } else { -1 }
    $reasons = @($skipped | ForEach-Object { $_.name + '=' + $_.reason }) -join '; '
    Assert-H25 'guard.operator-and-excluded-skipped' ($q4 -eq 0 -and $skipped.Count -eq 2) ('queued=' + $q4 + ' skipped=' + $reasons)

    $export = (Invoke-WebRequest -Uri ($base + '/export.csv') -UseBasicParsing -TimeoutSec 10).Content
    Assert-H25 'export.columns' ($export -match 'Status' -and $export -match 'Action') ('header=' + ($export.Split("`n")[0]))

    'FAILURES=' + $failures.Count
    if ($failures.Count -gt 0) { 'FAILED_NAMES=' + ($failures -join ', ') }
} finally {
    if ($null -ne $proc -and -not $proc.HasExited) { Stop-Process -Id $proc.Id -Force }
    Start-Sleep -Milliseconds 500
    'CONSOLE_PID_STOPPED=' + $proc.Id
}
