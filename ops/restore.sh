#!/usr/bin/env bash
# Restore the newest (or a given) backup from S3 into MySQL.
# Usage: ops/restore.sh [s3-key]     e.g. ops/restore.sh mysql/campus-20261212T033600Z.sql.gz
set -euo pipefail
. "$(dirname "$0")/lib.sh"
need aws kubectl
[ "${1:-}" = "-h" ] && { sed -n 2,3p "$0"; exit 0; }
BUCKET="$(kubectl -n "$NS" get configmap "$PREFIX-backup-config" -o jsonpath='{.data.BACKUP_BUCKET}')"
[ -n "$BUCKET" ] || die "backup bucket unknown; run ops/secrets-sync.sh"
KEY="${1:-$(aws s3api list-objects-v2 --bucket "$BUCKET" --prefix mysql/ --query 'sort_by(Contents,&LastModified)[-1].Key' --output text)}"
[ -n "$KEY" ] && [ "$KEY" != "None" ] || die "no backups found in s3://$BUCKET/mysql/"
echo "restoring s3://$BUCKET/$KEY"
aws s3 cp "s3://$BUCKET/$KEY" - | gunzip | \
  kubectl -n "$NS" exec -i "$MYSQL_POD" -- bash -c 'mysql -uroot -p"$(cat /run/secrets/mysql/root-password)"'
echo "restore finished"
