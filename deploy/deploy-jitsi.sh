#!/usr/bin/env bash
set -euo pipefail

source "$HOME/jitsi.env"

exec 9>"$HOME/.medmanage-jitsi.lock"
flock -n 9 || exit 0

cd "$REPO_DIR"
if [[ "$(git branch --show-current)" != "$BRANCH" ]]; then
    echo "Check out $BRANCH before deploying." >&2
    exit 1
fi

# Deploy only when the jitsi folder's contents changed since the last deploy
# that passed its health check.
DEPLOYED_FILE="$HOME/.medmanage-jitsi.deployed"
git fetch origin "$BRANCH"
TREE="$(git rev-parse FETCH_HEAD:jitsi)"
if [[ "$TREE" == "$(cat "$DEPLOYED_FILE" 2>/dev/null || true)" && "${1:-}" != --force ]]; then
    exit 0
fi

if ! git merge-base --is-ancestor HEAD FETCH_HEAD; then
    echo "Local commits prevent a fast-forward deploy." >&2
    exit 1
fi
git merge --ff-only FETCH_HEAD

source "$REPO_DIR/deploy/infisical.sh"
cd "$JITSI_DIR"
irun docker compose up -d --pull always --force-recreate 9>&-

# Retry until the core services are running. Runs under irun because Compose
# needs the Infisical variables to read the file. The deployed hash is saved
# only on success, so a failed deploy is tried again on the next run.
if irun bash -c '
    for attempt in 1 2 3 4 5 6; do
        sleep 10
        running="$(docker compose ps --services --filter status=running)"
        ok=1
        for svc in web prosody jicofo jvb; do
            grep -qxF "$svc" <<< "$running" || ok=0
        done
        [[ "$ok" -eq 1 ]] && exit 0
    done
    exit 1
' 9>&-; then
    echo "$TREE" > "$DEPLOYED_FILE"
else
    echo "Jitsi failed its health check." >&2
    exit 1
fi
