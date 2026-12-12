#!/usr/bin/env bash
# Rotation demo: new app_rw password in Secrets Manager -> MySQL -> Kubernetes -> app restarted.
# Usage: ops/rotate-app-password.sh
set -euo pipefail
. "$(dirname "$0")/lib.sh"
need aws kubectl python3
NEW="$(python3 -c 'import secrets as s,string as t; r=[s.choice(t.ascii_uppercase),s.choice(t.ascii_lowercase),s.choice(t.digits),s.choice("!@%^*-_#")]+[s.choice(t.ascii_letters+t.digits) for _ in range(18)]; s.SystemRandom().shuffle(r); print("".join(r))')"
# new password goes over stdin, never on a command line
kubectl -n "$NS" exec -i "$MYSQL_POD" -- bash -c \
  'read -r P; mysql -uroot -p"$(cat /run/secrets/mysql/root-password)" -e "ALTER USER \`app_rw\`@\`%\` IDENTIFIED BY '"'"'$P'"'"';"' <<<"$NEW"
aws secretsmanager put-secret-value --region "$REGION" --secret-id "$PREFIX/mysql-app-rw-password" --secret-string "$NEW" >/dev/null
"$(dirname "$0")/secrets-sync.sh"
kubectl -n "$NS" rollout restart deploy/"$APP_DEPLOY"
kubectl -n "$NS" rollout status deploy/"$APP_DEPLOY" --timeout=180s
echo "rotated app_rw password; app restarted with the new value"
