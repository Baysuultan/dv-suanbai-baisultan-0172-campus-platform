#!/usr/bin/env bash
# Register a self-hosted GitHub Actions runner on the k3s server node (Learner Lab cannot do OIDC).
# The runner uses the node's instance profile for ECR, so no cloud keys live in GitHub.
# Usage (on your laptop): ops/setup-runner.sh <registration-token>
#   token: GitHub repo -> Settings -> Actions -> Runners -> New self-hosted runner (valid 1h)
set -euo pipefail
. "$(dirname "$0")/lib.sh"
need aws terraform
TOKEN="${1:-}"; [ -n "$TOKEN" ] || die "usage: $0 <registration-token>"
REPO_URL="https://github.com/Baysuultan/$PREFIX-campus-platform"
VER="2.338.2"
ID="$(terraform -chdir="$(dirname "$0")/../infra/terraform" output -raw server_instance_id)"
read -r -d '' SCRIPT <<SH || true
set -eu # SSM AWS-RunShellScript runs /bin/sh (dash): no pipefail
id runner >/dev/null 2>&1 || useradd -m -s /bin/bash runner
usermod -aG docker runner
install -d -o runner -g runner /home/runner/.kube
install -o runner -g runner -m 600 /etc/rancher/k3s/k3s.yaml /home/runner/.kube/config
cd /home/runner && mkdir -p actions-runner && cd actions-runner
[ -f config.sh ] || { curl -sSL -o r.tgz https://github.com/actions/runner/releases/download/v$VER/actions-runner-linux-x64-$VER.tar.gz && tar xzf r.tgz && rm r.tgz; }
chown -R runner:runner /home/runner
sudo -u runner ./config.sh --unattended --replace --url $REPO_URL --token $TOKEN --name $PREFIX-runner --labels $PREFIX
./svc.sh install runner && ./svc.sh start
SH
CMD_ID="$(aws ssm send-command --instance-ids "$ID" --document-name AWS-RunShellScript \
  --parameters "$(python3 -c 'import json,sys; print(json.dumps({"commands":[sys.argv[1]]}))' "$SCRIPT")" \
  --query Command.CommandId --output text)"
echo "SSM command $CMD_ID sent; check: aws ssm get-command-invocation --command-id $CMD_ID --instance-id $ID"
