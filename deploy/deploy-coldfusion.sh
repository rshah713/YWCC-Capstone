#!/usr/bin/env bash
set -euo pipefail

source "$HOME/coldfusion.env"

exec 9>"$HOME/.medmanage-coldfusion.lock"
flock -n 9 || exit 0

cd "$REPO_DIR"
if [[ "$(git branch --show-current)" != "$BRANCH" ]]; then
    echo "Check out $BRANCH before deploying." >&2
    exit 1
fi

# Deploy only when the coldfusion folder's contents changed since the last
# deploy that passed its health check.
DEPLOYED_FILE="$HOME/.medmanage-coldfusion.deployed"
git fetch origin "$BRANCH"
TREE="$(git rev-parse FETCH_HEAD:coldfusion)"
if [[ "$TREE" == "$(cat "$DEPLOYED_FILE" 2>/dev/null || true)" && "${1:-}" != --force ]]; then
    exit 0
fi

if ! git merge-base --is-ancestor HEAD FETCH_HEAD; then
    echo "Local commits prevent a fast-forward deploy." >&2
    exit 1
fi
git merge --ff-only FETCH_HEAD

source "$REPO_DIR/deploy/infisical.sh"
cd "$CF_DIR"
box install
irun bash -e -c '
    box server stop || true
    box server start medical_management_app --force --noSaveSettings
' 9>&-

# Retry the health check while the server starts. The deployed hash is saved
# only on success, so a failed deploy is tried again on the next run.
for attempt in 1 2 3 4 5 6; do
    sleep 10
    if curl -fsS --max-time 10 -o /dev/null "$CF_HEALTH_URL"; then
        echo "$TREE" > "$DEPLOYED_FILE"
        exit 0
    fi
done
echo "ColdFusion failed its health check." >&2
exit 1
