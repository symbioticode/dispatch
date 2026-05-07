# =============================================================================
# DISPATCH -- FST Team, NRC-CNRC
# Script      : migrate_structure_v2.ps1
# Purpose     : One-time migration from flat root to dispatch/ v2 structure.
#               Run ONCE from the repo root on the authoring machine.
#               Safe to re-run (idempotent -- skips if already done).
# Usage       : .\migrate_structure_v2.ps1
# =============================================================================

Set-StrictMode -Version Latest
$ErrorActionPreference = "Continue"

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $root

function Write-OK   { param($t) Write-Host "[OK]   $t" -ForegroundColor Green }
function Write-Info { param($t) Write-Host "[INFO] $t" -ForegroundColor Cyan }
function Write-Warn { param($t) Write-Host "[WARN] $t" -ForegroundColor Yellow }
function Write-Err  { param($t) Write-Host "[ERR]  $t" -ForegroundColor Red }

Write-Host ""
Write-Host "[....] DISPATCH structure migration v1 -> v2" -ForegroundColor Magenta
Write-Info "Root: $root"
Write-Host ""

# -- Create target directories ------------------------------------------------
$dirs = @(
    "docs",
    "scripts",
    (Join-Path "scripts" "endpoint-setup"),
    (Join-Path "scripts" "user-software"),
    "_work"
)

foreach ($d in $dirs) {
    $p = Join-Path $root $d
    if (-not (Test-Path $p)) {
        New-Item -ItemType Directory -Path $p -Force | Out-Null
        Write-OK "Created: $d\"
    } else {
        Write-Info "Exists : $d\"
    }
}

Write-Host ""

# -- Move rules ---------------------------------------------------------------
# Format: @{ From = "current relative path"; To = "target relative path" }
# Only files that exist at root and need to move.
$moves = @(
    # Documentation
    @{ From = "DISPATCH-ARCH-v1.0.md";           To = Join-Path "docs" "DISPATCH-ARCH-v1.0.md" }
    @{ From = "DISPATCH-PHASES.md";               To = Join-Path "docs" "DISPATCH-PHASES.md" }
    @{ From = "DISPATCH-VISION-v1.0.md";          To = Join-Path "docs" "DISPATCH-VISION-v1.0.md" }
    @{ From = "DISPATCH_Script_Lifecycle_v1.0.docx"; To = Join-Path "docs" "DISPATCH_Script_Lifecycle_v1.0.docx" }
    @{ From = "KB-DISPATCH-001.md";               To = Join-Path "docs" "KB-DISPATCH-001.md" }
    @{ From = "SECURITY_OBSERVATIONS.md";         To = Join-Path "docs" "SECURITY_OBSERVATIONS.md" }
    @{ From = "JOURNAL.md";                       To = Join-Path "docs" "JOURNAL.md" }
    @{ From = "README.md";                        To = Join-Path "docs" "README.md" }
    @{ From = "DISPATCH_README.md";               To = Join-Path "docs" "DISPATCH_README.md" }

    # PS endpoint scripts
    @{ From = "wsl_ubuntu_install.txt";           To = Join-Path "scripts" "endpoint-setup" "wsl_ubuntu_install.txt" }
    @{ From = "wsl_ubuntu_install_allusers.txt";  To = Join-Path "scripts" "endpoint-setup" "wsl_ubuntu_install_allusers.txt" }
    @{ From = "wsl_ubuntu_install.manifest.yml";  To = Join-Path "scripts" "endpoint-setup" "wsl_ubuntu_install.manifest.yml" }

    # Bash / Linux scripts
    @{ From = "openfoam12_install_apt.sh";        To = Join-Path "scripts" "user-software" "openfoam12_install_apt.sh" }
    @{ From = "openfoam8_install_source.txt";     To = Join-Path "scripts" "user-software" "openfoam8_install_source.txt" }

    # Work files (already in docs\ per current state -- move to _work)
    @{ From = Join-Path "_work" "VMID=103.txt";      To = Join-Path "_work" "VMID=103.txt" }
    @{ From = Join-Path "_work" "wsl_install_review.txt"; To = Join-Path "_work" "wsl_install_review.txt" }
)

Write-Info "Processing file moves..."
Write-Host ""

$moved   = 0
$skipped = 0
$missing = 0

foreach ($m in $moves) {
    $src = Join-Path $root $m.From
    $dst = Join-Path $root $m.To

    # Skip if source and destination are the same path
    if ($src -eq $dst) {
        Write-Info "Same  : $($m.From)"
        $skipped++
        continue
    }

    # Skip if destination already exists (idempotent)
    if (Test-Path $dst) {
        Write-Info "Done  : $($m.To) (already in place)"
        $skipped++
        continue
    }

    # Skip if source does not exist
    if (-not (Test-Path $src)) {
        Write-Warn "Miss  : $($m.From) (not found -- skip)"
        $missing++
        continue
    }

    # Move via git mv to preserve history
    $rel_src = $m.From -replace "\\", "/"
    $rel_dst = $m.To   -replace "\\", "/"
    git mv $rel_src $rel_dst 2>$null
    if ($LASTEXITCODE -eq 0) {
        Write-OK "Moved : $($m.From) -> $($m.To)"
        $moved++
    } else {
        # Fallback: plain Move-Item if not tracked by git
        Move-Item -Path $src -Destination $dst -Force
        Write-OK "MoveI : $($m.From) -> $($m.To) (not git-tracked)"
        $moved++
    }
}

Write-Host ""
Write-Info "Moves: $moved   Skipped: $skipped   Missing: $missing"

# -- Copy new deploy.ps1 to root (if not already current version) -------------
Write-Host ""
Write-Info "Checking deploy.ps1 version..."

$deployPath = Join-Path $root "deploy.ps1"
$versionLine = Get-Content $deployPath -ErrorAction SilentlyContinue | Where-Object { $_ -match "Version\s*:\s*2\." }
if ($versionLine) {
    Write-Info "deploy.ps1 is already v2.x -- no replacement needed."
} else {
    Write-Warn "deploy.ps1 appears to be v1.x."
    Write-Warn "Replace it with the v2.0.0 version from Claude before committing."
}

# -- Summary and next steps ---------------------------------------------------
Write-Host ""
Write-Host "[....] Migration complete" -ForegroundColor Magenta
Write-Host ""
Write-Host "  Next steps:" -ForegroundColor Cyan
Write-Host "  1. Review git status: git status"
Write-Host "  2. Replace deploy.ps1 with v2.0.0 if not done"
Write-Host "  3. Verify .gitignore is at repo root"
Write-Host "  4. Run: .\deploy.ps1 -Message 'refactor: directory structure v2'"
Write-Host "  5. On the VM: .\deploy.ps1 -Pull"
Write-Host ""
