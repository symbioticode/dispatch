#!/bin/bash
# ============================================
# deploy.sh – NRC GitLabC Workflow
# Linux equivalent of deploy.ps1
# One-command Git sync from Ubuntu machines
#
# Usage (from repo root /opt/ubuntu-nodes):
#   bash deploy.sh                        # deploy all pending files
#   bash deploy.sh -m "fix: message"      # custom commit message
#   bash deploy.sh --pull                 # pull only
#   bash deploy.sh --status               # show status only
#   bash deploy.sh --push-reports         # force push phase0 reports
# ============================================

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$REPO_ROOT"

GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; CYAN='\033[0;36m'; NC='\033[0m'
ok()   { echo -e "${GREEN}[OK]${NC}   $1"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
info() { echo -e "${CYAN}[INFO]${NC} $1"; }
err()  { echo -e "${RED}[ERR]${NC}  $1"; }

# ── Parse args ────────────────────────────────
CUSTOM_MSG=""
MODE="deploy"

while [[ $# -gt 0 ]]; do
  case "$1" in
    -m|--message) CUSTOM_MSG="$2"; shift 2 ;;
    --pull)        MODE="pull"; shift ;;
    --status)      MODE="status"; shift ;;
    --push-reports) MODE="reports"; shift ;;
    *) shift ;;
  esac
done

info "Repository : $REPO_ROOT"
info "Branch     : $(git branch --show-current 2>/dev/null || echo 'unknown')"
info "User       : $(whoami)"
echo ""

# ── Pre-flight: SSH remote check ──────────────
REMOTE_URL=$(git remote get-url origin 2>/dev/null || echo "")
if [[ "$REMOTE_URL" == https://* ]]; then
  warn "Remote is HTTPS – switching to SSH..."
  SSH_URL=$(echo "$REMOTE_URL" | sed 's|https://\([^/]*\)/\(.*\)|git@\1:\2|')
  git remote set-url origin "$SSH_URL"
  ok "Remote switched to: $SSH_URL"
fi

# ── Modes ─────────────────────────────────────

if [[ "$MODE" == "status" ]]; then
  git status
  echo ""
  git log --oneline -5
  exit 0
fi

if [[ "$MODE" == "pull" ]]; then
  info "Pulling from origin/main..."
  git fetch origin
  git pull --ff-only origin main
  ok "Up to date"
  exit 0
fi

if [[ "$MODE" == "reports" ]]; then
  info "Force-adding phase0 reports..."
  git add -f nrc-linux-deploy/phase0/reports/ 2>/dev/null || true
  if git diff --cached --quiet; then
    warn "No new reports to commit"
  else
    git commit -m "audit($(hostname)): push reports $(date +%Y-%m-%d)"
    git push origin main
    ok "Reports pushed"
  fi
  exit 0
fi

# ── Full deploy ───────────────────────────────

# 1. Fetch
info "Fetching remote state..."
git fetch origin 2>/dev/null || true

# 2. Check local changes
LOCAL_CHANGES=$(git status --porcelain 2>/dev/null || echo "")
if [[ -z "$LOCAL_CHANGES" ]]; then
  info "No local changes – pulling latest..."
  git pull --ff-only origin main 2>/dev/null || true
  ok "Repository clean and up to date"
  git log --oneline -3
  exit 0
fi

info "Local changes:"
git status --short
echo ""

# 3. Stage all
info "Staging changes..."
git add --all

# Also force-add reports (often gitignored)
git add -f nrc-linux-deploy/phase0/reports/ 2>/dev/null || true

# 4. Build commit message
if [[ -z "$CUSTOM_MSG" ]]; then
  CHANGED=$(git diff --cached --name-only 2>/dev/null)
  SCOPE=""
  echo "$CHANGED" | grep -q "phase0" && SCOPE="${SCOPE}phase0,"
  echo "$CHANGED" | grep -q "phase1" && SCOPE="${SCOPE}phase1,"
  echo "$CHANGED" | grep -q "phase2" && SCOPE="${SCOPE}phase2,"
  echo "$CHANGED" | grep -q "phase3" && SCOPE="${SCOPE}phase3,"
  echo "$CHANGED" | grep -q "verify" && SCOPE="${SCOPE}verify,"
  echo "$CHANGED" | grep -q "config" && SCOPE="${SCOPE}config,"
  echo "$CHANGED" | grep -q "reports" && SCOPE="${SCOPE}reports,"
  SCOPE="${SCOPE%,}"
  [[ -z "$SCOPE" ]] && SCOPE="misc"
  CUSTOM_MSG="deploy(${SCOPE}): $(hostname) $(date '+%Y-%m-%d %H:%M')"
fi

info "Commit: $CUSTOM_MSG"
git commit -m "$CUSTOM_MSG"

# 5. Rebase before push
info "Rebasing on origin/main..."
if git pull --rebase origin main; then
  ok "Rebase clean"
else
  # Check for conflicts
  CONFLICTS=$(git diff --name-only --diff-filter=U 2>/dev/null || echo "")
  if [[ -n "$CONFLICTS" ]]; then
    err "Conflicts detected:"
    echo "$CONFLICTS" | while read -r f; do err "  $f"; done
    echo ""
    warn "Fix conflicts then run:"
    warn "  git add --all && git rebase --continue && bash deploy.sh"
    exit 1
  fi
fi

# 6. Push
info "Pushing to origin/main..."
if git push origin main; then
  ok "Deployed successfully"
else
  warn "Push failed – try: git push origin main"
  exit 1
fi

# 7. Summary
echo ""
ok "=== DEPLOY COMPLETE ==="
git log --oneline -3
echo ""

