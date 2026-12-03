#!/usr/bin/env bash
set -euo pipefail

source "$HOME/coldfusion.env"

MARKER="$HOME/.medmanage-coldfusion.deployed"
WATCH_PATHS=(coldfusion deploy/deploy-coldfusion.sh deploy/infisical.sh)

FORCE=0
if [[ "${1:-}" == --force ]]; then
    FORCE=1
fi

exec 9>"$HOME/.medmanage-coldfusion.lock"
flock -n 9 || exit 0

cd "$REPO_DIR"
if [[ "$(git branch --show-current)" != "$BRANCH" ]]; then
    echo "Check out $BRANCH before deploying." >&2
    exit 1
fi

# Fetch and fast-forward under a lock shared with deploy-jitsi.sh, in case
# both scripts still use the same clone. Released before any restart.
exec 8>"$HOME/.medmanage-git.lock"
flock -w 300 8

git fetch origin "$BRANCH"
TARGET="$(git rev-parse FETCH_HEAD)"

LAST_DEPLOYED=""
if [[ -f "$MARKER" ]]; then
    LAST_DEPLOYED="$(<"$MARKER")"
fi
if [[ "$LAST_DEPLOYED" == "$TARGET" && "$FORCE" -eq 0 ]]; then
    exit 0
fi

# Compare from the last successful deploy. With no usable marker, compare from
# the current checkout so the first run does not restart ColdFusion needlessly.
BASE="$(git rev-parse HEAD)"
if [[ -n "$LAST_DEPLOYED" ]] && git cat-file -e "${LAST_DEPLOYED}^{commit}" 2>/dev/null; then
    BASE="$LAST_DEPLOYED"
fi

if ! git merge-base --is-ancestor HEAD FETCH_HEAD; then
    echo "Local commits prevent a fast-forward deploy." >&2
    exit 1
fi
git merge --ff-only FETCH_HEAD

flock -u 8
exec 8>&-

# Only restart ColdFusion when ColdFusion's own files changed.
if [[ "$FORCE" -eq 0 ]] && git diff --quiet "$BASE" "$TARGET" -- "${WATCH_PATHS[@]}"; then
    echo "No ColdFusion changes between ${BASE:0:7} and ${TARGET:0:7}; leaving it running."
    echo "$TARGET" > "$MARKER"
    exit 0
fi

source "$REPO_DIR/deploy/infisical.sh"
cd "$CF_DIR"
box install
irun bash -e -c '
    # Meeting reminder emails link to this address. Without it they would point
    # at 127.0.0.1, which does not work for patients. Warn, but still deploy.
    if [[ -z "${APP_BASE_URL:-}" ]]; then
        echo "WARNING: APP_BASE_URL is not set in Infisical; meeting reminder emails will link to 127.0.0.1, which will not work for patients." >&2
    fi
    box server stop || true
    box server start medical_management_app --force --noSaveSettings
' 9>&-

# Health check: retry while the server starts.
healthy=0
for attempt in 1 2 3 4 5 6; do
    sleep 10
    if curl -fsS --max-time 10 -o /dev/null "$CF_HEALTH_URL"; then
        healthy=1
        break
    fi
    echo "ColdFusion health check attempt $attempt/6 failed" >&2
done

if [[ "$healthy" -ne 1 ]]; then
    echo "ColdFusion did not become healthy; will retry on the next run." >&2
    exit 1
fi

echo "$TARGET" > "$MARKER"
