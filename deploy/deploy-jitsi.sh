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

git fetch origin "$BRANCH"
if [[ "$(git rev-parse HEAD)" == "$(git rev-parse FETCH_HEAD)" && "${1:-}" != --force ]]; then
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
