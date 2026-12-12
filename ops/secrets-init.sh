#!/usr/bin/env bash
# Generate random values for every placeholder secret in Secrets Manager (run once after apply).
# Passwords satisfy the variant policy: >= 12 chars with a symbol. Nothing is printed.
# Usage: ops/secrets-init.sh [--force]   (--force regenerates = rotation of all values)
set -euo pipefail
PREFIX="dv-suanbai-baisultan-0172"
FORCE="${1:-}"
gen() { python3 -c 'import secrets as s,string as t; r=[s.choice(t.ascii_uppercase),s.choice(t.ascii_lowercase),s.choice(t.digits),s.choice("!@%^*-_#")]+[s.choice(t.ascii_letters+t.digits) for _ in range(18)]; s.SystemRandom().shuffle(r); print("".join(r))'; }
for name in mysql-root-password mysql-admin-password mysql-app-rw-password mysql-app-ro-password grafana-admin-password app-secret-key; do
  id="$PREFIX/$name"
  if [ "$FORCE" != "--force" ] && aws secretsmanager get-secret-value --secret-id "$id" >/dev/null 2>&1; then
    echo "skip $id (already has a value)"; continue
  fi
  if [ "$name" = app-secret-key ]; then
    value="$(python3 -c 'import secrets; print(secrets.token_urlsafe(48))')"
  else
    value="$(gen)"
  fi
  aws secretsmanager put-secret-value --secret-id "$id" --secret-string "$value" >/dev/null
  echo "set  $id"
done
