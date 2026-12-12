#!/usr/bin/env bash
# Health check of the public endpoint. Exit 1 if /healthz or /readyz fails.
# Usage: ops/healthcheck.sh <base-url>     e.g. ops/healthcheck.sh http://54.1.2.3
set -euo pipefail
URL="${1:-}"
[ -n "$URL" ] || { echo "usage: $0 <base-url>" >&2; exit 2; }
fail=0
for path in /healthz /readyz; do
  code="$(curl -s -o /dev/null -w '%{http_code}' --max-time 5 "$URL$path" || true)"
  echo "$path -> $code"
  [ "$code" = "200" ] || fail=1
done
exit "$fail"
