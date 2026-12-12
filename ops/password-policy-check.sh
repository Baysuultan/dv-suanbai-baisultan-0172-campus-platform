#!/usr/bin/env bash
# CI gate: the password policy endpoint must reject weak passwords and accept
# strong ones for this variant (min length 12, symbol required).
# Usage: ops/password-policy-check.sh [BASE_URL]   (default http://127.0.0.1:8000)
set -euo pipefail

BASE_URL="${1:-http://127.0.0.1:8000}"
WEAK=("Hostel2026Guest" "Sh0rt#pw" "password123" "hostelguests12!")
STRONG=("Hostel#2026Gst" "Gu3st-Check-In!2026")

check() { curl -fsS -X POST "$BASE_URL/api/admin/check-password" \
  -H 'content-type: application/json' -d "{\"password\":\"$1\"}" | python3 -c 'import json,sys; print(json.load(sys.stdin)["ok"])'; }

fail=0
for p in "${WEAK[@]}"; do
  if [[ "$(check "$p")" == "True" ]]; then echo "FAIL: weak password accepted: $p"; fail=1; else echo "ok: weak rejected: $p"; fi
done
for p in "${STRONG[@]}"; do
  if [[ "$(check "$p")" != "True" ]]; then echo "FAIL: strong password rejected: $p"; fail=1; else echo "ok: strong accepted: $p"; fi
done
exit "$fail"
