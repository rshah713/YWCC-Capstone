#!/usr/bin/env bash
set -euo pipefail

source "$HOME/jitsi.env"

MARKER="$HOME/.medmanage-jitsi.deployed"
WATCH_PATHS=(jitsi deploy/deploy-jitsi.sh deploy/infisical.sh)

FORCE=0
if [[ "${1:-}" == --force ]]; then
    FORCE=1
fi

exec 9>"$HOME/.medmanage-jitsi.lock"
flock -n 9 || exit 0

cd "$REPO_DIR"
if [[ "$(git branch --show-current)" != "$BRANCH" ]]; then
    echo "Check out $BRANCH before deploying." >&2
    exit 1
fi

# Fetch and fast-forward under a lock shared with deploy-coldfusion.sh, in case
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
# the current checkout so the first run does not restart Jitsi needlessly.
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

# Only touch Jitsi (and drop calls) when Jitsi's own files changed.
if [[ "$FORCE" -eq 0 ]] && git diff --quiet "$BASE" "$TARGET" -- "${WATCH_PATHS[@]}"; then
    echo "No Jitsi changes between ${BASE:0:7} and ${TARGET:0:7}; leaving it running."
    echo "$TARGET" > "$MARKER"
    exit 0
fi

source "$REPO_DIR/deploy/infisical.sh"
cd "$JITSI_DIR"
irun docker compose up -d --pull always --force-recreate 9>&-

# Health check: retry while the containers come up. Runs under irun because the
# compose file needs the Infisical variables to be parsed.
if ! irun bash -c '
    for attempt in 1 2 3 4 5 6; do
        sleep 10
        running="$(docker compose ps --services --filter status=running 2>/dev/null || true)"
        ok=1
        for svc in web prosody jicofo jvb; do
            grep -qxF "$svc" <<< "$running" || ok=0
        done
        if [[ "$ok" -eq 1 ]]; then
            exit 0
        fi
        echo "Jitsi health check attempt $attempt/6 failed" >&2
    done
    exit 1
' 9>&-; then
    echo "Jitsi did not become healthy; will retry on the next run." >&2
    exit 1
fi

echo "$TARGET" > "$MARKER"
