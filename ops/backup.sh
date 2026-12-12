#!/usr/bin/env bash
# On-demand backup: runs the scheduled CronJob once and waits for it.
# Usage: ops/backup.sh
set -euo pipefail
. "$(dirname "$0")/lib.sh"
need kubectl
JOB="manual-backup-$(date -u +%Y%m%d%H%M%S)"
kubectl -n "$NS" create job "$JOB" --from=cronjob/"$PREFIX-mysql-backup"
if ! kubectl -n "$NS" wait --for=condition=complete job/"$JOB" --timeout=300s; then
  kubectl -n "$NS" logs job/"$JOB" --all-containers || true
  die "backup job $JOB failed"
fi
kubectl -n "$NS" logs job/"$JOB" -c upload
