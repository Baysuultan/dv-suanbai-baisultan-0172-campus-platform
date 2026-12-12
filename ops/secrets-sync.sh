#!/usr/bin/env bash
# Sync step: AWS Secrets Manager -> Kubernetes Secrets (values never touch disk or stdout).
# Usage: ops/secrets-sync.sh   (needs aws + kubectl pointed at the cluster)
set -euo pipefail
. "$(dirname "$0")/lib.sh"
need aws kubectl
kubectl get ns "$NS" >/dev/null 2>&1 || kubectl create ns "$NS"

kubectl -n "$NS" create secret generic "$PREFIX-mysql-secrets" \
  --from-literal=root-password="$(secret mysql-root-password)" \
  --from-literal=admin-password="$(secret mysql-admin-password)" \
  --from-literal=app-rw-password="$(secret mysql-app-rw-password)" \
  --from-literal=app-ro-password="$(secret mysql-app-ro-password)" \
  --dry-run=client -o yaml | kubectl apply -f - >/dev/null

kubectl -n "$NS" create secret generic "$PREFIX-app-secrets" \
  --from-literal=db-password="$(secret mysql-app-rw-password)" \
  --from-literal=secret-key="$(secret app-secret-key)" \
  --dry-run=client -o yaml | kubectl apply -f - >/dev/null

BUCKET="$(terraform -chdir="$(dirname "$0")/../infra/terraform" output -raw backup_bucket)"
kubectl -n "$NS" create configmap "$PREFIX-backup-config" --from-literal=BACKUP_BUCKET="$BUCKET" \
  --dry-run=client -o yaml | kubectl apply -f - >/dev/null
echo "synced: $PREFIX-mysql-secrets, $PREFIX-app-secrets, $PREFIX-backup-config"
