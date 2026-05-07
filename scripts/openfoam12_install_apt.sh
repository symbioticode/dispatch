#!/bin/bash
# =============================================================================
# DISPATCH -- FST Team, NRC-CNRC
# Script      : openfoam12_install_apt.sh
# Category    : user-software
# Version     : 1.0.0
# Last tested : 2026-05-07
# Tested on   : Ubuntu 24.04 LTS (noble) -- WSL2 and bare metal
# Author      : FST Team
# GitLab      : dispatch/scripts/user-software/openfoam12_install_apt.sh
# Issue ref   : DISP-OF-002
#
# PURPOSE
#   Install OpenFOAM 12 via the official apt repository on Ubuntu 24.04.
#   OpenFOAM 12 natively supports Ubuntu 24.04 (noble) -- no compilation
#   required. This script automates the official procedure from:
#   https://openfoam.org/download/12-ubuntu/
#
# USAGE
#   Run as the TARGET USER (with sudo rights). NOT as root.
#   bash openfoam12_install_apt.sh
#
# EXECUTION CONTEXT
#   - Run as: regular user with sudo rights
#   - Install location: /opt/openfoam12/  (managed by apt)
#   - ParaView installed automatically as a dependency
#
# CONSTRAINTS HANDLED
#   - apt-key deprecated on 24.04: uses /etc/apt/trusted.gpg.d/ method
#   - universe repo may be missing: auto-enabled if detected missing
#   - MPICH conflict: detected and resolved automatically
#   - Existing OpenFOAM bashrc line: cleaned before adding new one
#   - WSL2: no display server for paraFoam (noted, not blocking)
#
# OUTPUT
#   /opt/openfoam12/                     (OpenFOAM installation)
#   $HOME/OpenFOAM/$USER-12/run/         (user run directory)
#   Console log (colour-coded)
#
# CHANGE LOG
#   v1.0.0 (2026-05)  Initial version for Ubuntu 24.04 / WSL2.
# =============================================================================

set -e

# -- Colour helpers -----------------------------------------------------------
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

ok()   { echo -e "${GREEN}[OK]${NC}    $1"; }
warn() { echo -e "${YELLOW}[WARN]${NC}  $1"; }
info() { echo -e "${CYAN}[INFO]${NC}  $1"; }
fail() { echo -e "${RED}[FAIL]${NC}  $1"; exit 1; }

echo ""
echo -e "${CYAN}================================================================${NC}"
echo -e "${CYAN}  DISPATCH -- OpenFOAM 12 Install -- Ubuntu 24.04${NC}"
echo -e "${CYAN}  User: $(whoami)   Host: $(hostname)${NC}"
echo -e "${CYAN}================================================================${NC}"
echo ""

# -- Sanity checks ------------------------------------------------------------
info "STEP 1 -- Sanity checks"

if [ "$(id -u)" -eq 0 ]; then
    fail "Do not run as root. Run as the target user with sudo rights."
fi

if [ -f /etc/os-release ]; then
    . /etc/os-release
    info "Detected OS: $PRETTY_NAME"
    if [ "$VERSION_ID" != "24.04" ] && [ "$VERSION_ID" != "22.04" ] && [ "$VERSION_ID" != "20.04" ]; then
        warn "OpenFOAM 12 supports Ubuntu 20.04/22.04/24.04. Detected: $VERSION_ID"
        warn "Proceeding -- but this configuration is untested."
    fi
else
    warn "Cannot detect OS version. Proceeding."
fi

if grep -qi microsoft /proc/version 2>/dev/null; then
    info "WSL2 environment detected."
    warn "ParaView (paraFoam) requires a display server."
    warn "On WSL2: install VcXsrv or use WSLg (Windows 11) for GUI support."
    warn "OpenFOAM solvers run fine without a display."
fi

ok "Sanity checks passed."

# -- Add OpenFOAM repository --------------------------------------------------
info "STEP 2 -- Adding OpenFOAM apt repository"

# Use trusted.gpg.d method -- apt-key is deprecated on Ubuntu 22.04+
KEYFILE="/etc/apt/trusted.gpg.d/openfoam.asc"

if [ -f "$KEYFILE" ]; then
    warn "OpenFOAM GPG key already present at $KEYFILE. Skipping."
else
    info "Downloading OpenFOAM GPG key..."
    sudo sh -c "wget -q -O - https://dl.openfoam.org/gpg.key > $KEYFILE"
    ok "GPG key installed: $KEYFILE"
fi

# Check if repo already added
if grep -rq "dl.openfoam.org" /etc/apt/sources.list /etc/apt/sources.list.d/ 2>/dev/null; then
    warn "OpenFOAM repository already in apt sources. Skipping add-apt-repository."
else
    info "Adding dl.openfoam.org repository..."
    sudo add-apt-repository -y http://dl.openfoam.org/ubuntu
    ok "Repository added."
fi

# -- Enable universe repo if missing ------------------------------------------
info "STEP 3 -- Checking universe repository"

if ! apt-cache policy 2>/dev/null | grep -q "universe"; then
    warn "Universe repository not enabled. Enabling..."
    sudo apt-add-repository -y universe
    ok "Universe repository enabled."
else
    ok "Universe repository already enabled."
fi

# -- Update package list ------------------------------------------------------
info "STEP 4 -- Updating package list"
sudo apt-get update -qq
ok "Package list updated."

# -- Install OpenFOAM 12 ------------------------------------------------------
info "STEP 5 -- Installing openfoam12"
info "This installs OpenFOAM 12 + ParaView. May take 5-15 minutes."

sudo apt-get install -y openfoam12
ok "openfoam12 installed."

# -- Check for MPICH conflict -------------------------------------------------
info "STEP 6 -- Checking for MPICH conflict"

if sudo update-alternatives --list mpi 2>/dev/null | grep -q "mpich"; then
    warn "MPICH detected as default mpi alternative."
    warn "Switching default mpi to OpenMPI to avoid gcc --showme:link error."
    sudo update-alternatives --set mpi /usr/lib/openmpi/include
    ok "mpi alternative set to OpenMPI."
else
    ok "No MPICH conflict detected."
fi

# -- Configure user shell environment -----------------------------------------
info "STEP 7 -- Configuring shell environment"

BASHRC="$HOME/.bashrc"
OF12_LINE=". /opt/openfoam12/etc/bashrc"

# Remove any existing OpenFOAM source lines (previous versions)
if grep -q "openfoam" "$BASHRC" 2>/dev/null; then
    warn "Existing OpenFOAM line found in ~/.bashrc. Replacing with v12."
    # Remove old lines safely -- no sed -i on WSL edge cases
    grep -v "openfoam" "$BASHRC" > "$BASHRC.tmp" && mv "$BASHRC.tmp" "$BASHRC"
fi

echo "" >> "$BASHRC"
echo "# OpenFOAM 12 -- added by DISPATCH openfoam12_install_apt.sh" >> "$BASHRC"
echo "$OF12_LINE" >> "$BASHRC"
ok "Added to ~/.bashrc: $OF12_LINE"

# Source for current shell
# shellcheck disable=SC1091
. /opt/openfoam12/etc/bashrc
ok "OpenFOAM 12 environment sourced in current shell."

# -- Verification -------------------------------------------------------------
info "STEP 8 -- Verification"

OF_VER=$(foamVersion 2>/dev/null || echo "NOT_FOUND")
if [ "$OF_VER" = "NOT_FOUND" ]; then
    warn "foamVersion not found. Try: source ~/.bashrc && foamVersion"
else
    ok "foamVersion: $OF_VER"
fi

if command -v foamRun >/dev/null 2>&1; then
    ok "foamRun binary: $(which foamRun)"
else
    warn "foamRun not found in PATH. Source ~/.bashrc and retry."
fi

# -- Create user run directory ------------------------------------------------
info "STEP 9 -- Creating user run directory"

mkdir -p "$FOAM_RUN" 2>/dev/null && ok "Run directory: $FOAM_RUN" \
    || warn "Could not create FOAM_RUN. Source ~/.bashrc first, then: mkdir -p \$FOAM_RUN"

# -- Quick tutorial test (optional) -------------------------------------------
info "STEP 10 -- Optional: run pitzDailySteady tutorial"
echo ""
echo "  To verify the installation with the standard tutorial:"
echo ""
echo "    source ~/.bashrc"
echo "    cd \$FOAM_RUN"
echo "    cp -r \$FOAM_TUTORIALS/incompressibleFluid/pitzDailySteady ."
echo "    cd pitzDailySteady"
echo "    blockMesh"
echo "    foamRun"
echo ""
if grep -qi microsoft /proc/version 2>/dev/null; then
    echo "  WSL2 note: paraFoam requires WSLg or VcXsrv for display."
    echo "  On Windows 11 with WSLg: paraFoam runs natively."
    echo "  On Windows 10: install VcXsrv and set DISPLAY=:0 first."
    echo ""
fi

# -- Summary ------------------------------------------------------------------
echo -e "${CYAN}================================================================${NC}"
echo -e "${GREEN}  OpenFOAM 12 -- Install Complete${NC}"
echo -e "${CYAN}================================================================${NC}"
echo ""
echo "  Install dir  : /opt/openfoam12"
echo "  foamVersion  : $OF_VER"
echo "  Run dir      : $FOAM_RUN"
echo ""
echo "  Next steps:"
echo "    1. source ~/.bashrc            (or open a new terminal)"
echo "    2. foamRun -help               (confirm installation)"
echo "    3. Run the tutorial above      (functional verification)"
echo ""
echo "  To upgrade later:"
echo "    sudo apt update && sudo apt install --only-upgrade openfoam12"
echo ""
echo -e "${CYAN}================================================================${NC}"
echo ""
