# Local-only Phase 3 harness. No real package installation is performed.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
if(-not(Test-Path (Join-Path $root 'server.txt'))){$root='C:\TEMP\dispatch'}
$port=18081;$out=Join-Path $root '_work\ui-dryrun-output';$jobs=Join-Path $root '_work\ui-dryrun-jobs'
New-Item -ItemType Directory -Force -Path $out,$jobs|Out-Null
$server=Join-Path $root 'server.txt';$serverLog=Join-Path $jobs 'server.log'
$cmd="`$env:DISPATCH_ROOT='$root';`$env:DISPATCH_PORT='$port';`$env:DISPATCH_OUTPUT_DIR='$out';`$env:DISPATCH_JOB_ROOT='$jobs';Get-Content '$server' -Raw -Encoding ASCII|Invoke-Expression"
$process=Start-Process powershell.exe -ArgumentList @('-NoProfile','-NonInteractive','-ExecutionPolicy','Bypass','-Command',$cmd) -RedirectStandardOutput $serverLog -RedirectStandardError ($serverLog+'.err') -PassThru -WindowStyle Hidden
try{
  $ready=$false;foreach($n in 1..50){try{$health=Invoke-RestMethod "http://localhost:$port/health" -TimeoutSec 1;$ready=$true;break}catch{Start-Sleep -Milliseconds 100}}
  if(-not $ready -or $health.phase -ne 5 -or $health.version -ne '0.6.3'){throw 'health failed'}
  $catalog=Invoke-RestMethod "http://localhost:$port/catalog";if($catalog.apps.Count -ne 4){throw 'catalog failed'};if(@($catalog.apps|Where-Object uiEnabled -eq $false).Count -ne 2){throw 'catalog readiness failed'}
  $page=(Invoke-WebRequest "http://localhost:$port/" -UseBasicParsing).Content;if($page -notmatch 'v0.6.3 / Phase 5' -or $page -notmatch 'Validate remote channel' -or $page -notmatch 'Connection address \(runtime only, optional\)'){throw 'versioned remote UI markers missing'}
  try{Invoke-RestMethod "http://localhost:$port/deploy" -Method Post -ContentType 'application/json' -Body '{"machine":"DRYRUN-LOCAL","appId":"nextcloud-desktop","dryRun":true,"validateChannel":false}'|Out-Null;throw 'disabled app was accepted'}catch{if($_.Exception.Response.StatusCode.value__ -ne 400){throw}}
  try{Invoke-RestMethod "http://localhost:$port/deploy" -Method Post -ContentType 'application/json' -Body '{"machine":"NRC063774","appId":"entrust-certificate-identity","dryRun":false,"validateChannel":false,"confirmation":"DEPLOY:NRC063774:entrust-certificate-identity"}'|Out-Null;throw 'unapproved real app was accepted'}catch{if($_.Exception.Response.StatusCode.value__ -ne 400){throw}}
  $body='{"machine":"DRYRUN-LOCAL","appId":"cisco-secure-client","dryRun":true,"validateChannel":false}'
  $start=Invoke-RestMethod "http://localhost:$port/deploy" -Method Post -ContentType 'application/json' -Body $body
  foreach($n in 1..40){$status=Invoke-RestMethod "http://localhost:$port/status/$($start.jobId)";if($status.state -in @('success','failure')){break};Start-Sleep -Milliseconds 250}
  if($status.state -ne 'success'){throw 'job did not succeed'}
  if($status.jobType -ne 'local-deploy'){throw 'local routing failed'}
  $log=$status.logs -join "`n";if($log -notmatch 'winget disabled by deployment policy'){throw 'winget policy decision absent'};if($log -match 'Trying winget id|winget failed|winget timed out'){throw 'unexpected winget attempt'}
  $signal=Get-Content $status.signalPath -Raw|ConvertFrom-Json
  if($signal.meta.method_used -ne 'dry-run-msi-direct' -or $signal.meta.method_path -ne 'direct_staged_package' -or $signal.meta.installer_type -ne 'msi' -or $signal.meta.winget_attempted -ne $false -or $signal.meta.winget_outcome -ne 'policy_disabled'){throw 'D-SIG method distinction invalid'}
  $report=Get-ChildItem $out -Filter 'Dispatch_cisco-secure-client_*.html'|Sort-Object LastWriteTime -Descending|Select-Object -First 1
  $html=Get-Content $report.FullName -Raw;if($html -notmatch 'dry-run-msi-direct' -or $html -notmatch 'winget disabled by deployment policy'){throw 'HTML method distinction invalid'}
  [pscustomobject]@{Result='PASS';JobId=$start.jobId;State=$status.state;Score=$signal.score;MethodUsed=$signal.meta.method_used;MethodPath=$signal.meta.method_path;WingetAttempted=$signal.meta.winget_attempted;WingetOutcome=$signal.meta.winget_outcome;Flags=($signal.flags -join ',')}|ConvertTo-Json
}finally{Stop-Process -Id $process.Id -Force -ErrorAction SilentlyContinue}
