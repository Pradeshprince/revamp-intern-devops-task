#!/usr/bin/env bash
set -euo pipefail

BASE="$1"
TAG="$2"
REGISTRY_HOST="$3"
REGION="$4"
PORT="$5"

RELEASE="$BASE/releases/$TAG"
OLD_RELEASE=""

unset REGISTRY IMAGE_TAG NGINX_PORT

if [ -L "$BASE/current" ]; then
    OLD_RELEASE=$(readlink -f "$BASE/current")
    test -f "$OLD_RELEASE/.env"
fi

compose() {
    local directory="$1"
    shift

    docker compose \
        -p revamp-app \
        --env-file "$directory/.env" \
        -f "$directory/docker-compose.yml" "$@"
}

verify() {
    for path in users products orders; do
        echo "Verifying /api/$path"

        curl -fsS \
            --retry 5 \
            --retry-delay 2 \
            --retry-all-errors \
            --max-time 10 \
            "http://127.0.0.1:$PORT/api/$path" || return 1

        echo
    done
}

activate() {
    compose "$1" up -d \
        --no-build \
        --pull never \
        --force-recreate \
        --wait \
        --wait-timeout 120 \
        --remove-orphans || return 1

    verify || return 1
}

test -f "$RELEASE/docker-compose.yml"
test -f "$RELEASE/nginx/default.conf"

cat > "$RELEASE/.env" <<ENV
REGISTRY=$REGISTRY_HOST/
IMAGE_TAG=$TAG
NGINX_PORT=$PORT
ENV

(
    trap 'docker logout "$REGISTRY_HOST" || echo "WARNING: ECR logout failed"' EXIT

    echo "Authenticating with Amazon ECR"

    aws ecr get-login-password --region "$REGION" |
        docker login --username AWS \
            --password-stdin "$REGISTRY_HOST"

    echo "Pulling release $TAG"

    compose "$RELEASE" config --quiet
    compose "$RELEASE" pull
)

echo "Deploying release $TAG"

if activate "$RELEASE"; then
    if [ -n "$OLD_RELEASE" ]; then
        ln -sfn "$OLD_RELEASE" "$BASE/previous"
    fi

    ln -sfn "$RELEASE" "$BASE/current"

    echo "$TAG deployed at $(date -u +%FT%TZ)" \
        >> "$BASE/releases.log"

    echo "DEPLOYMENT SUCCESSFUL: $TAG"
else
    echo "DEPLOYMENT FAILED: $TAG" >&2

    compose "$RELEASE" logs --tail=50 || true

    if [ -n "$OLD_RELEASE" ]; then
        echo "Restoring previous release"

        if activate "$OLD_RELEASE"; then
            echo "ROLLBACK SUCCESSFUL"
            echo "$TAG rolled back at $(date -u +%FT%TZ)" \
                >> "$BASE/releases.log"
        else
            echo "ROLLBACK FAILED - manual recovery required" >&2
        fi
    else
        echo "No previous release available"
        compose "$RELEASE" down --remove-orphans || true
    fi

    exit 1
fi
