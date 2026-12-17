#!/usr/bin/env bash
# Promotes one digest-pinned API image to staging or production (M6-04).
#
# Writes TRUEREPORT_API_IMAGE into the target env file (deploy/.env for
# production, deploy/staging.env for staging), records the previous reference
# for rollback, then pulls and recreates ONLY the api service and waits for its
# Docker healthcheck.
#
# Promotion is digest-pinned: pass a reference containing @sha256:... . A tag
# is resolved to its manifest digest first, and `latest` is refused.
#
# Usage:
#   ./promote.sh --env-file staging.env --image <registry>/<image>@sha256:<digest>
#   ./promote.sh --env-file .env --image <registry>/<image>:v1.2.3
#   ./promote.sh --env-file .env --rollback
#
# Options:
#   --env-file <path>   target env file (required)
#   --image <ref>       image reference (digest or tag; latest refused)
#   --rollback          re-promote the previous reference recorded for this file
#   --yes               skip the confirmation prompt
#   --env-only          write the env file only; do not pull/recreate the api
#   --timeout <sec>     healthcheck wait, default 180
#   -h, --help          this help
#
# Runbook: deploy/IMAGE-PIPELINE.md
set -euo pipefail

DEPLOY_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
PROMOTION_DIR="$DEPLOY_DIR/.promotion"

ENV_FILE=""
IMAGE=""
ROLLBACK=0
ASSUME_YES=0
ENV_ONLY=0
TIMEOUT_SECONDS=180

usage() {
  awk 'NR == 1 { next } /^#/ { sub(/^# ?/, ""); print; next } { exit }' "$0"
}

while [ $# -gt 0 ]; do
  case "$1" in
    --env-file) ENV_FILE=${2:-}; shift 2 ;;
    --image) IMAGE=${2:-}; shift 2 ;;
    --rollback) ROLLBACK=1; shift ;;
    --yes|-y) ASSUME_YES=1; shift ;;
    --env-only) ENV_ONLY=1; shift ;;
    --timeout) TIMEOUT_SECONDS=${2:-180}; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown argument: $1" >&2; usage >&2; exit 2 ;;
  esac
done

fail() { echo "error: $*" >&2; exit 1; }

[ -n "$ENV_FILE" ] || fail "--env-file is required (deploy/.env or deploy/staging.env)"
[ -f "$ENV_FILE" ] || fail "env file not found: $ENV_FILE"
ENV_FILE=$(CDPATH= cd -- "$(dirname -- "$ENV_FILE")" && pwd)/$(basename -- "$ENV_FILE")
ENV_NAME=$(basename -- "$ENV_FILE")
IS_STAGING=0
if [ "$ENV_NAME" = "staging.env" ] || grep -q '^COMPOSE_PROJECT_NAME=truereport-staging$' "$ENV_FILE"; then
  IS_STAGING=1
fi
PREV_FILE="$PROMOTION_DIR/$ENV_NAME.previous"

current_image() {
  local value
  value=$(awk -F= '/^TRUEREPORT_API_IMAGE=/{sub(/^TRUEREPORT_API_IMAGE=/, ""); print; exit}' "$ENV_FILE")
  if [ -n "$value" ]; then printf '%s' "$value"; return; fi
  if [ "$IS_STAGING" -eq 1 ]; then printf '%s' "truereport-api:staging"; else printf '%s' "truereport-api:local"; fi
}
CURRENT=$(current_image)

if [ "$ROLLBACK" -eq 1 ]; then
  [ -f "$PREV_FILE" ] || fail "no previous image recorded at $PREV_FILE - nothing to roll back to"
  IMAGE=$(grep -v '^#' "$PREV_FILE" | head -n1)
fi

[ -n "$IMAGE" ] || fail "pass --image <reference> or --rollback (see deploy/IMAGE-PIPELINE.md)"
case "$IMAGE" in *:latest) fail "refusing ':latest' - promotion is digest-pinned" ;; esac

case "$IMAGE" in
  *@sha256:*) ;;
  *)
    command -v docker >/dev/null 2>&1 || fail "docker is required to resolve $IMAGE to a digest"
    echo "Resolving digest for $IMAGE ..."
    DIGEST=$(docker buildx imagetools inspect "$IMAGE" --format '{{.Manifest.Digest}}' | head -n1)
    [ -n "$DIGEST" ] || fail "could not resolve $IMAGE to a digest - pass @sha256:<digest>"
    IMAGE="${IMAGE%%@*}@$DIGEST"
    ;;
esac
printf '%s' "$IMAGE" | grep -Eq '@sha256:[0-9a-f]{64}$' || fail "not digest-pinned: $IMAGE"

echo
echo "Environment : $ENV_FILE"
echo "Current     : $CURRENT"
echo "New         : $IMAGE"
echo

if [ "$ASSUME_YES" -ne 1 ]; then
  printf 'Promote this image? [y/N] '
  read -r ANSWER
  case "$ANSWER" in y|Y|yes|YES) ;; *) echo "Aborted."; exit 1 ;; esac
fi

mkdir -p "$PROMOTION_DIR"
printf '%s\n' "$CURRENT" > "$PREV_FILE"

if grep -q '^TRUEREPORT_API_IMAGE=' "$ENV_FILE"; then
  awk -v image="$IMAGE" '/^TRUEREPORT_API_IMAGE=/{print "TRUEREPORT_API_IMAGE=" image; next} {print}' "$ENV_FILE" > "$ENV_FILE.tmp"
  mv "$ENV_FILE.tmp" "$ENV_FILE"
else
  printf 'TRUEREPORT_API_IMAGE=%s\n' "$IMAGE" >> "$ENV_FILE"
fi
echo "Wrote TRUEREPORT_API_IMAGE to $ENV_FILE (previous: $CURRENT)"

if [ "$ENV_ONLY" -eq 1 ]; then
  echo "Env only (--env-only): pull and recreate the api service yourself."
  exit 0
fi

COMPOSE_ARGS=(--env-file "$ENV_FILE" -f "$DEPLOY_DIR/docker-compose.yml")
if [ "$IS_STAGING" -eq 1 ]; then COMPOSE_ARGS+=(-f "$DEPLOY_DIR/docker-compose.staging.yml"); fi

cd "$DEPLOY_DIR"
docker compose "${COMPOSE_ARGS[@]}" pull api || fail "docker compose pull failed - env updated; rollback: ./promote.sh --env-file '$ENV_FILE' --rollback"
docker compose "${COMPOSE_ARGS[@]}" up -d --no-build api || fail "docker compose up failed - rollback: ./promote.sh --env-file '$ENV_FILE' --rollback"

CONTAINER_ID=$(docker compose "${COMPOSE_ARGS[@]}" ps -q api | head -n1)
[ -n "$CONTAINER_ID" ] || fail "api container not found after up"

DEADLINE=$(( $(date +%s) + TIMEOUT_SECONDS ))
STATUS=unknown
while [ "$(date +%s)" -lt "$DEADLINE" ]; do
  sleep 5
  STATUS=$(docker inspect --format '{{.State.Health.Status}}' "$CONTAINER_ID" 2>/dev/null || echo unknown)
  echo "  api health: $STATUS"
  if [ "$STATUS" = "healthy" ]; then break; fi
done

[ "$STATUS" = "healthy" ] || fail "api did not become healthy within ${TIMEOUT_SECONDS}s (last: $STATUS) - rollback: ./promote.sh --env-file '$ENV_FILE' --rollback"
echo "Promotion complete: $IMAGE is healthy."
