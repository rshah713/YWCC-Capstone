#!/usr/bin/env bash
# aws/start_coldfusion.sh - deploy script for ColdFusion
#
# First time setup:
#   1. git clone https://github.com/rshah713/YWCC-Capstone.git
#   2. chmod +x aws/start_coldfusion.sh
#   3. infisical login   (must be the same user who runs this script)
#   4. cd coldfusion && box install

set -euo pipefail

# Paths ---------------------------------------------------------------------------
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="${REPO_ROOT:-$(dirname "$SCRIPT_DIR")}"
CF_DIR="${CF_DIR:-$REPO_ROOT/coldfusion}"
LOG_DIR="${LOG_DIR:-$HOME/ywcc-logs}"
LOG_FILE="$LOG_DIR/start_coldfusion.log"
LOCK_FILE="$LOG_DIR/start_coldfusion.lock"

# Cron-safe PATH: covers common install locations without loading a shell profile
export PATH="/usr/local/bin:/usr/bin:/bin:$HOME/.local/bin:$HOME/bin"

BOX_BIN="${BOX_BIN:-box}"
INFISICAL_BIN="${INFISICAL_BIN:-infisical}"

SERVER_NAME="medical_management_app"

# Logging ---------------------------------------------------------------------------
mkdir -p "$LOG_DIR"

log() {
    local level="$1"
    shift
    printf '%s [coldfusion] [%s] %s\n' \
        "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" "$level" "$*" \
        >> "$LOG_FILE"
}

log_info()  { log "INFO"  "$@"; }
log_warn()  { log "WARN"  "$@"; }
log_error() { log "ERROR" "$@"; }

# Duplicate Lock ---------------------------------------------------------------------------
exec 9>"$LOCK_FILE"
if ! flock -n 9; then
    log_info "Another instance of this script is already running; exiting"
    exit 0
fi
# Lock is held for the rest of the script; released automatically on exit.

# Dependency checks ---------------------------------------------------------------------------
command -v "$BOX_BIN"       &>/dev/null || { log_error "Required command not found: $BOX_BIN";       exit 1; }
command -v "$INFISICAL_BIN" &>/dev/null || { log_error "Required command not found: $INFISICAL_BIN"; exit 1; }
command -v git               &>/dev/null || { log_error "Required command not found: git";             exit 1; }

# Working directory checks ---------------------------------------------------------------------------
if [[ ! -d "$CF_DIR" ]]; then
    log_error "ColdFusion directory not found: $CF_DIR"
    exit 1
fi

if [[ ! -f "$CF_DIR/server.json" ]]; then
    log_error "server.json not found in $CF_DIR"
    exit 1
fi

# Git commit hash check ---------------------------------------------------------------------------
cd "$REPO_ROOT"

log_info "Fetching remote refs"
if ! git fetch origin >> "$LOG_FILE" 2>&1; then
    log_error "git fetch failed; leaving server as-is"
    exit 1
fi

LOCAL_HASH="$(git rev-parse HEAD)"
REMOTE_HASH="$(git rev-parse '@{u}' 2>/dev/null)" || {
    log_error "Could not resolve upstream tracking ref; ensure this branch tracks a remote branch"
    exit 1
}

if [[ "$LOCAL_HASH" == "$REMOTE_HASH" ]]; then
    log_info "Already at latest commit $LOCAL_HASH; nothing to do"
    exit 0
fi

log_info "New commits available: local=$LOCAL_HASH remote=$REMOTE_HASH"

# Pull latest code ---------------------------------------------------------------------------
log_info "Pulling latest code (ff-only)"
if ! git pull --ff-only >> "$LOG_FILE" 2>&1; then
    log_error "git pull --ff-only failed; resolve manually then re-run"
    exit 1
fi

NEW_HASH="$(git rev-parse HEAD)"
log_info "Updated to commit $NEW_HASH"

# Stop the existing server ---------------------------------------------------------------------------
cd "$CF_DIR"

log_info "Stopping existing server '$SERVER_NAME'"
stop_exit=0
"$BOX_BIN" server stop "$SERVER_NAME" >> "$LOG_FILE" 2>&1 || stop_exit=$?
if [[ $stop_exit -ne 0 ]]; then
    log_warn "box server stop exited with code $stop_exit (server may not have been running)"
fi

# Verify Infisical authentication ---------------------------------------------------------------------------
log_info "Verifying Infisical authentication"
if ! "$INFISICAL_BIN" run -- true &>/dev/null; then
    log_error "Infisical authentication check failed; ensure this user is logged in or INFISICAL_TOKEN is set"
    exit 1
fi

# Start the server ---------------------------------------------------------------------------
log_info "Starting server '$SERVER_NAME' with new code and secrets"
start_exit=0
"$INFISICAL_BIN" run -- "$BOX_BIN" server start "$SERVER_NAME" >> "$LOG_FILE" 2>&1 || start_exit=$?

if [[ $start_exit -ne 0 ]]; then
    log_error "box server start exited with code $start_exit (see output above)"
    exit 1
fi

# Post-start health check ---------------------------------------------------------------------------
server_is_running() {
    local status_output
    status_output="$("$BOX_BIN" server status "$SERVER_NAME" 2>&1)" || true
    grep -qi "running" <<< "$status_output"
}

if server_is_running; then
    log_info "ColdFusion deploy successful at commit $NEW_HASH; server '$SERVER_NAME' is running"
    exit 0
else
    log_error "box server start returned 0 but server '$SERVER_NAME' is not in a running state"
    exit 1
fi
