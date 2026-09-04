# Local-only Phase 3 harness. It starts server.txt in a job and drives the HTTP API.
# It does not represent the target execution model and performs no real installation.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$port=18081
$out=Join-Path (Join-Path $root '_work') 'ui-dryrun-output'
$jobs=Join-Path (Join-Path $root '_work') 'ui-dryrun-jobs'
New-Item -ItemType Directory -Force -Path $out,$jobs|Out-Null
$server=Join-Path $root 'server.txt'
$job=Start-Job -ScriptBlock { param($s,$r,$o,$j); $env:DISPATCH_ROOT=$r;$env:DISPATCH_PORT=[string]$o;$env:DISPATCH_OUTPUT_DIR=$o;$env:DISPATCH_JOB_ROOT=$j;Get-Content $s -Raw -Encoding ASCII|Invoke-Expression } -ArgumentList $server,$root,$port,$out,$jobs
try {
  $ready=$false; foreach($n in 1..50){try{$h=Invoke-RestMethod "http://localhost:$port/health" -TimeoutSec 1;$ready=$true;break}catch{Start-Sleep -Milliseconds 100}}
  if(-not $ready -or $h.phase -ne 3){throw 'health failed'}
  $catalog=Invoke-RestMethod "http://localhost:$port/catalog"; if($catalog.apps.Count -ne 2){throw 'catalog count failed'}
  $body=('{"machine":"UI-DRYRUN","appId":"cisco-secure-client","dryRun":true}')
  $start=Invoke-RestMethod "http://localhost:$port/deploy" -Method Post -ContentType 'application/json' -Body $body
  if(-not $start.jobId){throw 'job id missing'}
  $terminal=$null; foreach($n in 1..40){$status=Invoke-RestMethod "http://localhost:$port/status/$($start.jobId)";if($status.state -in @('success','failure','finished')){$terminal=$status;break};Start-Sleep -Milliseconds 250}
  if(-not $terminal -or $terminal.state -ne 'success'){throw ("ui job failed: {0}" -f ($terminal|ConvertTo-Json -Compress))}
  if(-not $terminal.signalPath -or -not (Test-Path $terminal.signalPath)){throw 'signal path missing'}
  $signal=Get-Content $terminal.signalPath -Raw|ConvertFrom-Json; if($signal.meta.dry_run -ne $true -or $signal.app_id -ne 'cisco-secure-client'){throw 'signal invalid'}
  Write-Output ('UI_DRYRUN=PASS jobId=' + $start.jobId + ' score=' + $signal.score + ' state=' + $terminal.state)
} finally {Stop-Job $job -ErrorAction SilentlyContinue;Receive-Job $job -ErrorAction SilentlyContinue;Remove-Job $job -Force -ErrorAction SilentlyContinue}
