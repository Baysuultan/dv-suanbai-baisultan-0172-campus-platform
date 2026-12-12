#!/usr/bin/env bash
# Deploy (or roll back) a given image tag. Used by CD and by hand.
# Usage: ops/deploy.sh <ecr-repo-url> <tag> [sha]
#   rollback: ops/deploy.sh <ecr-repo-url> <previous-tag>   or   kubectl rollout undo
set -euo pipefail
. "$(dirname "$0")/lib.sh"
need kubectl
REPO="${1:-}"; TAG="${2:-}"; SHA="${3:-$TAG}"
[ -n "$REPO" ] && [ -n "$TAG" ] || die "usage: $0 <ecr-repo-url> <tag> [sha]"
[ "$TAG" != "latest" ] || die "never deploy :latest"
DIR="$(mktemp -d)"; trap 'rm -rf "$DIR"' EXIT
cp -r "$(dirname "$0")/../k8s/." "$DIR/"
sed -i "s|APP_IMAGE|$REPO:$TAG|; s|APP_SHA|$SHA|; s|APP_VERSION_TAG|$TAG|" "$DIR/app.yaml"
kubectl apply -k "$DIR"
kubectl -n "$NS" rollout status deploy/"$APP_DEPLOY" --timeout=300s
