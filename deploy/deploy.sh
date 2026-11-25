#!/usr/bin/env bash
#
# deploy.sh - updates the MedManage server from GitHub and restarts it.
#
# What it does:
#   1. Checks GitHub for new commits on the deploy branch (does nothing if there are none)
#   2. Stops ColdFusion (box server stop) and Jitsi (docker compose down)
#   3. Replaces the code with exactly what's on GitHub (git reset --hard)
#   4. Starts ColdFusion and Jitsi again, with secrets from Infisical
#
# Usage:
#   ./deploy/deploy.sh            normal run (cron): only deploys if there are new commits
#   ./deploy/deploy.sh --force    redeploy even if nothing changed (first setup, after a reboot)
#
# Server-only settings and secrets go in ~/.medmanage-deploy.env (never commit that file).
# See deploy/README.md for setup steps.

set -euo pipefail

# ---------- Settings (override any of these in ~/.medmanage-deploy.env) ----------
ENV_FILE="${ENV_FILE:-$HOME/.medmanage-deploy.env}"
if [ -f "$ENV_FILE" ]; then
    # shellcheck disable=SC1090
    source "$ENV_FILE"
fi

REPO_DIR="${REPO_DIR:-$HOME/YWCC-Capstone}"
BRANCH="${BRANCH:-main}"
CF_DIR="${CF_DIR:-$REPO_DIR/coldfusion}"
JITSI_DIR="${JITSI_DIR:-$REPO_DIR/jitsi/jitsi-docker-jitsi-meet-fca3e3a}"
# Which apps run on THIS server. If ColdFusion and Jitsi are on separate EC2
# instances, set the other one to "no" in that server's ~/.medmanage-deploy.env
DEPLOY_COLDFUSION="${DEPLOY_COLDFUSION:-yes}"
DEPLOY_JITSI="${DEPLOY_JITSI:-yes}"

# Infisical settings. The names Matt uses (INFISICAL_UNIVERSAL_AUTH_CLIENT_ID,
# INFISICAL_UNIVERSAL_AUTH_CLIENT_SECRET, INFISICAL_ENVIRONMENT, INFISICAL_SECRET_PATH)
# can be pasted into the env file as-is.
INFISICAL_CLIENT_ID="${INFISICAL_CLIENT_ID:-${INFISICAL_UNIVERSAL_AUTH_CLIENT_ID:-}}"
INFISICAL_CLIENT_SECRET="${INFISICAL_CLIENT_SECRET:-${INFISICAL_UNIVERSAL_AUTH_CLIENT_SECRET:-}}"
INFISICAL_PROJECT_ID="${INFISICAL_PROJECT_ID:-e2c3147d-3aa8-41d8-a52c-412c78918064}"
INFISICAL_ENV="${INFISICAL_ENV:-${INFISICAL_ENVIRONMENT:-prod}}"
CF_SECRETS_PATH="${CF_SECRETS_PATH:-/internal_secrets/coldfusion_stack}"
JITSI_SECRETS_PATH="${JITSI_SECRETS_PATH:-/internal_secrets/jitsi_stack}"
# If this server runs only one app and INFISICAL_SECRET_PATH is set, use it for that app
if [ -n "${INFISICAL_SECRET_PATH:-}" ]; then
    if [ "$DEPLOY_COLDFUSION" = "yes" ] && [ "$DEPLOY_JITSI" != "yes" ]; then
        CF_SECRETS_PATH="$INFISICAL_SECRET_PATH"
    elif [ "$DEPLOY_JITSI" = "yes" ] && [ "$DEPLOY_COLDFUSION" != "yes" ]; then
        JITSI_SECRETS_PATH="$INFISICAL_SECRET_PATH"
    fi
fi
LOG_FILE="${LOG_FILE:-$HOME/deploy.log}"
LOCK_FILE="${LOCK_FILE:-/tmp/medmanage-deploy.lock}"

# cron runs with a very small PATH, so add the usual places box, infisical and docker live
export PATH="/usr/local/bin:/usr/bin:/bin:/usr/local/sbin:/usr/sbin:$HOME/bin:$HOME/.local/bin:$PATH"

# ---------- Logging ----------
# Keep the log from growing forever (start over when it passes ~5 MB)
if [ -f "$LOG_FILE" ] && [ "$(stat -c %s "$LOG_FILE")" -gt 5000000 ]; then
    mv "$LOG_FILE" "$LOG_FILE.old"
fi
exec >>"$LOG_FILE" 2>&1

log() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*"; }

# If any step fails, say so clearly in the log
trap 'log "!!!!! DEPLOY FAILED at line $LINENO. Site may be down. Fix the problem, then run: deploy/deploy.sh --force"' ERR

# ---------- Only one deploy at a time ----------
exec 9>"$LOCK_FILE"
if ! flock -n 9; then
    log "Another deploy is still running, skipping this one"
    exit 0
fi

FORCE="no"
if [ "${1:-}" = "--force" ]; then
    FORCE="yes"
fi

# ---------- 1. Check GitHub for new commits ----------
cd "$REPO_DIR"
git fetch --quiet origin "$BRANCH"
LOCAL=$(git rev-parse HEAD)
REMOTE=$(git rev-parse "origin/$BRANCH")

if [ "$LOCAL" = "$REMOTE" ] && [ "$FORCE" = "no" ]; then
    exit 0   # nothing new, leave everything running
fi
log "===== Deploying $BRANCH: ${LOCAL:0:7} -> ${REMOTE:0:7} (force=$FORCE, coldfusion=$DEPLOY_COLDFUSION, jitsi=$DEPLOY_JITSI) ====="

# ---------- Infisical login (only when there is something to deploy) ----------
# If a machine identity is set in the env file, log in with it (works from cron).
# Otherwise, use whatever Infisical login already exists on the server.
INFISICAL_ARGS=(--env="$INFISICAL_ENV")
if [ -n "${INFISICAL_CLIENT_ID:-}" ] && [ -n "${INFISICAL_CLIENT_SECRET:-}" ]; then
    INFISICAL_TOKEN=$(infisical login --method=universal-auth \
        --client-id="$INFISICAL_CLIENT_ID" \
        --client-secret="$INFISICAL_CLIENT_SECRET" \
        --silent --plain)
    INFISICAL_ARGS+=(--token="$INFISICAL_TOKEN" --projectId="$INFISICAL_PROJECT_ID")
fi

# Runs a command with the Jitsi secrets loaded (docker-compose.yml reads CONFIG etc. from them)
with_jitsi_secrets() {
    infisical run "${INFISICAL_ARGS[@]}" --path="$JITSI_SECRETS_PATH" -- "$@"
}

# ---------- 2. Stop the running apps before replacing their files ----------
if [ "$DEPLOY_COLDFUSION" = "yes" ]; then
    log "Stopping ColdFusion"
    (cd "$CF_DIR" && box server stop) || log "ColdFusion was not running (that's OK)"
fi

if [ "$DEPLOY_JITSI" = "yes" ] && [ -d "$JITSI_DIR" ]; then
    log "Stopping Jitsi"
    (cd "$JITSI_DIR" && with_jitsi_secrets docker compose down) || log "Jitsi was not running (that's OK)"
fi

# ---------- 3. Replace the code with exactly what's on GitHub ----------
# This throws away any edits made directly on the server
# (including the changes CommandBox makes to server.json when it starts).
git checkout --quiet "$BRANCH" 2>/dev/null || git checkout --quiet -b "$BRANCH" "origin/$BRANCH"
git reset --hard --quiet "origin/$BRANCH"
log "Code is now at $(git rev-parse --short HEAD): $(git log -1 --pretty=%s)"

# ---------- 4. Start ColdFusion with secrets from Infisical ----------
if [ "$DEPLOY_COLDFUSION" = "yes" ]; then
    log "Starting ColdFusion"
    cd "$CF_DIR"
    box install
    infisical run "${INFISICAL_ARGS[@]}" --path="$CF_SECRETS_PATH" -- box server start medical_management_app --force

    # Give ColdFusion time to start, then check the sign-in page responds
    sleep 30
    if curl -fsS -o /dev/null "http://127.0.0.1:9091/signin.cfm"; then
        log "ColdFusion is responding"
    else
        log "WARNING: ColdFusion started but /signin.cfm is not responding yet. Check: box server log"
    fi
fi

# ---------- 5. Update and start Jitsi with secrets from Infisical ----------
if [ "$DEPLOY_JITSI" = "yes" ] && [ -d "$JITSI_DIR" ]; then
    log "Updating and starting Jitsi"
    cd "$JITSI_DIR"
    with_jitsi_secrets docker compose pull
    with_jitsi_secrets docker compose up -d
elif [ "$DEPLOY_JITSI" = "yes" ]; then
    log "No Jitsi folder at $JITSI_DIR, skipping Jitsi"
fi

log "===== Deploy finished ====="