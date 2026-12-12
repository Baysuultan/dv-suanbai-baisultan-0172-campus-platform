#!/usr/bin/env bash
# Fetch the k3s kubeconfig from the server node over SSM (no SSH) and point it at the Elastic IP.
# Usage: ops/get-kubeconfig.sh [output-file]
set -euo pipefail
OUT="${1:-$HOME/.kube/hostel-guests.yaml}"
TF_DIR="$(cd "$(dirname "$0")/../infra/terraform" && pwd)"
ID="$(terraform -chdir="$TF_DIR" output -raw server_instance_id)"
IP="$(terraform -chdir="$TF_DIR" output -raw server_public_ip)"

CMD_ID="$(aws ssm send-command --instance-ids "$ID" --document-name AWS-RunShellScript \
  --parameters 'commands=["cat /etc/rancher/k3s/k3s.yaml"]' --query Command.CommandId --output text)"
for _ in $(seq 1 30); do
  STATUS="$(aws ssm get-command-invocation --command-id "$CMD_ID" --instance-id "$ID" --query Status --output text 2>/dev/null || true)"
  [ "$STATUS" = "Success" ] && break
  [ "$STATUS" = "Failed" ] && { echo "SSM command failed" >&2; exit 1; }
  sleep 2
done
mkdir -p "$(dirname "$OUT")"
aws ssm get-command-invocation --command-id "$CMD_ID" --instance-id "$ID" \
  --query StandardOutputContent --output text | sed "s/127.0.0.1/$IP/" > "$OUT"
chmod 600 "$OUT"
echo "export KUBECONFIG=$OUT"
