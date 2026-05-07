# =============================================================================
# deploy.ps1 -- DISPATCH FST Team, NRC-CNRC
# Version     : 2.0.0
# GitLab      : dispatch/deploy.ps1
#
# PURPOSE
#   One-command Git sync for all DISPATCH nodes.
#   Auto-detects whether running on the authoring machine or the lab VM
#   and applies the correct behaviour for each.
#
# NODES
#   Authoring machine (ta machine)  : commit + push to GitLabC
#   Lab VM (dispatch-win11-uefi)    : pull only -- never pushes
#   GitLabC                         : remote origin (source of truth)
#
# USAGE
#   .\deploy.ps1                        # auto-detect node, full sync
#   .\deploy.ps1 -Message "fix: x"      # custom commit message
#   .\deploy.ps1 -Pull                  # pull only (force, any node)
#   .\deploy.ps1 -Status                # show git status + node info
#   .\deploy.ps1 -Node author           # force author mode (override detection)
#   .\deploy.ps1 -Node vm               # force VM mode (override detection)
#
# DIRECTORY STRUCTURE (v2.0)
#   dispatch\
#   ├── deploy.ps1
#   ├── .gitignore
#   ├── docs\                   documentation
#   ├── scripts\
#   │   ├── endpoint-setup\     PS .txt scripts for Windows endpoints
#   │   └── user-software\      Bash scripts for WSL/Linux
#   └── _work\                  local scratch -- gitignored
#
# SKILL COMPLIANCE (powershell-windows-patterns)
#   [1] ASCII only -- no Unicode, no em-dash, no emoji
#   [2] Parentheses around each cmdlet in logical operators
#   [3] Join-Path for all file paths
#   [4] $null / empty check before .Count or .Length
#
# CHANGE LOG
#   v1.0.0  Initial version (NRC Linux Deploy Workflow)
#   v2.0.0  Rewritten for DISPATCH. Node detection, directory structure v2,
#           SKILL compliance, scope detection updated for new folder layout.
# =============================================================================

param(
    [string]$Message = "",
    [string]$Node    = "auto",   # auto | author | vm
    [switch]$Pull,
    [switch]$Status
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Continue"

$RepoRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $RepoRoot

# -- Colour helpers -----------------------------------------------------------
function Write-OK   { param($t) Write-Host "[OK]   $t" -ForegroundColor Green }
function Write-Warn { param($t) Write-Host "[WARN] $t" -ForegroundColor Yellow }
function Write-Info { param($t) Write-Host "[INFO] $t" -ForegroundColor Cyan }
function Write-Err  { param($t) Write-Host "[ERR]  $t" -ForegroundColor Red }
function Write-Head { param($t) Write-Host "`n[....] $t" -ForegroundColor Magenta }

# -- Node detection -----------------------------------------------------------
# VM hostname is set during Proxmox provisioning to "DISPATCH-VM"
# Authoring machine is anything else.
# Override with -Node author|vm if detection is wrong.

function Get-NodeRole {
    param([string]$Override)
    if ($Override -eq "author") { return "author" }
    if ($Override -eq "vm")     { return "vm" }
    $h = $env:COMPUTERNAME.ToUpper()
    if (($h -match "DISPATCH") -or ($h -match "VM104") -or ($h -match "WIN11")) {
        return "vm"
    }
    return "author"
}

$nodeRole = Get-NodeRole -Override $Node

Write-Head "DISPATCH deploy.ps1 v2.0.0"
Write-Info "Machine  : $env:COMPUTERNAME"
Write-Info "Node role: $nodeRole"
Write-Info "Repo     : $RepoRoot"
Write-Info "Branch   : $(git branch --show-current 2>$null)"
Write-Host ""

# -- Status mode --------------------------------------------------------------
if ($Status) {
    Write-Head "Git Status"
    git status
    Write-Host ""
    Write-Head "Recent commits"
    git log --oneline -5
    Write-Host ""
    Write-Head "Node info"
    Write-Info "Role     : $nodeRole"
    Write-Info "Machine  : $env:COMPUTERNAME"
    Write-Info "Can push : $(if ($nodeRole -eq 'author') { 'yes' } else { 'no -- VM pulls only' })"
    exit 0
}

# -- Pull-only mode (forced, any node) ----------------------------------------
if ($Pull) {
    Write-Head "Pull only"
    git fetch origin 2>$null
    $pullResult = git pull --ff-only origin main 2>&1
    if ($LASTEXITCODE -eq 0) {
        Write-OK "Up to date"
        git log --oneline -3
    } else {
        Write-Warn "ff-only failed -- trying rebase pull..."
        git pull --rebase origin main
        Write-OK "Rebase pull done"
    }
    exit 0
}

# =============================================================================
# VM node: pull only, never push
# =============================================================================
if ($nodeRole -eq "vm") {
    Write-Head "VM node -- pull only"
    Write-Info "This node consumes from GitLabC. It does not push."
    Write-Info "To push changes, work from the authoring machine."
    Write-Host ""

    git fetch origin 2>$null

    $localChanges = git status --porcelain 2>$null
    if ($localChanges) {
        Write-Warn "Local uncommitted changes detected on VM:"
        git status --short
        Write-Warn "These changes will NOT be pushed. Stash or discard before pulling."
        Write-Host ""
        $stash = Read-Host "Stash local changes and pull? [y/N]"
        if ($stash -eq "y") {
            git stash
            Write-OK "Changes stashed."
        } else {
            Write-Warn "Pull aborted. Resolve manually."
            exit 1
        }
    }

    git pull --ff-only origin main
    Write-OK "VM synced with GitLabC."
    git log --oneline -3
    exit 0
}

# =============================================================================
# Author node: full commit + push cycle
# =============================================================================
Write-Head "Author node -- commit and push"

# 1. Fetch
Write-Info "Fetching remote state..."
git fetch origin 2>$null

# 2. Check local changes
$localChanges = git status --porcelain 2>$null
if (-not $localChanges) {
    Write-Info "No local changes. Pulling latest..."
    git pull --ff-only origin main 2>$null
    Write-OK "Repository clean and up to date."
    git log --oneline -3
    exit 0
}

Write-Info "Local changes:"
git status --short
Write-Host ""

# 3. Stage all
Write-Info "Staging all changes..."
git add --all

# 4. Auto-generate commit message from changed files and folder scope
if (-not $Message) {
    $changed = git diff --cached --name-only 2>$null
    $scopes  = [System.Collections.Generic.List[string]]::new()

    foreach ($f in $changed) {
        # SKILL [2]: parentheses on each condition
        if ($f -match "scripts[\\/]endpoint-setup") { if (-not $scopes.Contains("endpoint-setup")) { $scopes.Add("endpoint-setup") } }
        elseif ($f -match "scripts[\\/]user-software") { if (-not $scopes.Contains("user-software")) { $scopes.Add("user-software") } }
        elseif ($f -match "docs[\\/]")    { if (-not $scopes.Contains("docs"))    { $scopes.Add("docs")    } }
        elseif ($f -match "_work[\\/]")   { if (-not $scopes.Contains("work"))    { $scopes.Add("work")    } }
        elseif ($f -match "deploy\.ps1")  { if (-not $scopes.Contains("deploy"))  { $scopes.Add("deploy")  } }
        elseif ($f -match "\.gitignore")  { if (-not $scopes.Contains("config"))  { $scopes.Add("config")  } }
        else                              { if (-not $scopes.Contains("misc"))    { $scopes.Add("misc")    } }
    }

    $scope = if (($scopes -and $scopes.Count -gt 0)) { $scopes -join "," } else { "misc" }
    $Message = "deploy($scope): $env:COMPUTERNAME $(Get-Date -Format 'yyyy-MM-dd HH:mm')"
}

Write-Info "Commit: $Message"
git commit -m $Message

# 5. Rebase before push
Write-Info "Rebasing on origin/main..."
$rebaseOut = git pull --rebase origin main 2>&1
if ($LASTEXITCODE -eq 0) {
    Write-OK "Rebase clean."
} else {
    $conflicts = git diff --name-only --diff-filter=U 2>$null
    if ($conflicts) {
        Write-Err "Conflicts detected:"
        $conflicts | ForEach-Object { Write-Err "  $_" }
        Write-Warn "Fix conflicts, then:"
        Write-Warn "  git add --all"
        Write-Warn "  git rebase --continue"
        Write-Warn "  .\deploy.ps1"
        exit 1
    }
    Write-Warn "Rebase output: $rebaseOut"
}

# 6. Push
Write-Info "Pushing to origin/main..."
git push origin main
if ($LASTEXITCODE -eq 0) {
    Write-OK "Pushed to GitLabC."
} else {
    Write-Err "Push failed."
    Write-Warn "Try: git push origin main"
    exit 1
}

# 7. Summary
Write-Host ""
Write-OK "=== DEPLOY COMPLETE ==="
Write-Info "Node  : $nodeRole ($env:COMPUTERNAME)"
Write-Info "Scope : $scope"
git log --oneline -3
Write-Host ""
