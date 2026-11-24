#!/usr/bin/env bash
# aws/start_jitsi.sh - deploy script for Jitsi
#
# First time setup:
#   1. git clone https://github.com/rshah713/YWCC-Capstone.git
#   2. chmod +x aws/start_jitsi.sh
#   3. infisical login   (must be the same user who runs this script)

set -euo pipefail

# Paths ---------------------------------------------------------------------------
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="${REPO_ROOT:-$(dirname "$SCRIPT_DIR")}"
JITSI_DIR="${JITSI_DIR:-$REPO_ROOT/jitsi/jitsi-docker-jitsi-meet-fca3e3a}"
LOG_DIR="${LOG_DIR:-$HOME/ywcc-logs}"
LOG_FILE="$LOG_DIR/start_jitsi.log"

# Cron-safe PATH: covers common install locations without loading a shell profile
export PATH="/usr/local/bin:/usr/bin:/bin:$HOME/.local/bin:$HOME/bin"

DOCKER_BIN="${DOCKER_BIN:-docker}"
INFISICAL_BIN="${INFISICAL_BIN:-infisical}"

# Services that must be running for the stack to be considered healthy
REQUIRED_SERVICES=(web prosody jicofo jvb)

# Logging ---------------------------------------------------------------------------
mkdir -p "$LOG_DIR"

log() {
    local level="$1"
    shift
    printf '%s [jitsi] [%s] %s\n' \
        "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" "$level" "$*" \
        >> "$LOG_FILE"
}

log_info()  { log "INFO"  "$@"; }
log_error() { log "ERROR" "$@"; }

# Dependency checks ---------------------------------------------------------------------------
command -v "$DOCKER_BIN"    &>/dev/null || { log_error "Required command not found: $DOCKER_BIN";    exit 1; }
command -v "$INFISICAL_BIN" &>/dev/null || { log_error "Required command not found: $INFISICAL_BIN"; exit 1; }
command -v git               &>/dev/null || { log_error "Required command not found: git";             exit 1; }

"$DOCKER_BIN" compose version &>/dev/null || { log_error "docker compose plugin is not available";                    exit 1; }
"$DOCKER_BIN" info            &>/dev/null || { log_error "Docker daemon is not running or is not accessible"; exit 1; }

# Working directory checks ---------------------------------------------------------------------------
if [[ ! -d "$JITSI_DIR" ]]; then
    log_error "Jitsi directory not found: $JITSI_DIR"
    exit 1
fi

if [[ ! -f "$JITSI_DIR/docker-compose.yml" ]]; then
    log_error "docker-compose.yml not found in $JITSI_DIR"
    exit 1
fi

# Git commit hash check ---------------------------------------------------------------------------
cd "$REPO_ROOT"

log_info "Fetching remote refs"
if ! git fetch origin >> "$LOG_FILE" 2>&1; then
    log_error "git fetch failed; leaving containers as-is"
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

# Verify Infisical authentication before touching containers ---------------------------------------------------------------------------
cd "$JITSI_DIR"

log_info "Verifying Infisical authentication"
if ! "$INFISICAL_BIN" run -- true &>/dev/null; then
    log_error "Infisical authentication check failed; ensure this user is logged in or INFISICAL_TOKEN is set"
    exit 1
fi

# Tear down existing stack ---------------------------------------------------------------------------
log_info "Tearing down existing Jitsi stack"
if ! "$INFISICAL_BIN" run -- "$DOCKER_BIN" compose down >> "$LOG_FILE" 2>&1; then
    log_error "docker compose down failed (see output above)"
    exit 1
fi

# Bring stack back up with fresh secrets ---------------------------------------------------------------------------
log_info "Starting Jitsi stack with new code and secrets"
if ! "$INFISICAL_BIN" run -- "$DOCKER_BIN" compose up -d >> "$LOG_FILE" 2>&1; then
    log_error "docker compose up -d failed (see output above)"
    exit 1
fi

# Post-start health check ---------------------------------------------------------------------------
sleep 3

post_running="$("$DOCKER_BIN" compose ps --services --filter status=running 2>/dev/null || true)"
failed_services=()

for svc in "${REQUIRED_SERVICES[@]}"; do
    if ! grep -qxF "$svc" <<< "$post_running"; then
        failed_services+=("$svc")
    fi
done

if [[ ${#failed_services[@]} -gt 0 ]]; then
    log_error "Deploy completed but these services are not running: ${failed_services[*]}"
    exit 1
fi

log_info "Jitsi deploy successful at commit $NEW_HASH; running: ${REQUIRED_SERVICES[*]}"
exit 0
