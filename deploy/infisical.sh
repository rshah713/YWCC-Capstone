#!/usr/bin/env bash

irun() {
    if ! command -v infisical >/dev/null 2>&1; then
        curl -1sLf 'https://artifacts-cli.infisical.com/setup.deb.sh' | sudo -E bash
        sudo apt-get update && sudo apt-get install -y infisical
    fi

    local token
    token=$(
        infisical login \
            --method=universal-auth \
            --client-id="$INFISICAL_UNIVERSAL_AUTH_CLIENT_ID" \
            --client-secret="$INFISICAL_UNIVERSAL_AUTH_CLIENT_SECRET" \
            --silent --plain
    ) || return

    INFISICAL_TOKEN="$token" infisical run \
        --projectId="$INFISICAL_PROJECT_ID" \
        --env="$INFISICAL_ENVIRONMENT" \
        --path="$INFISICAL_SECRET_PATH" -- "$@"
}
