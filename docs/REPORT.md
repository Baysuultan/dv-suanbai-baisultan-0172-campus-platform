# CSS4003 · Final Project Report — Hostel guests

| | |
|---|---|
| Student | Suanbai Baisultan |
| Repository | https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform |
| Final commit / tag | `final` → <SHA> |
| Track | AWS (Learner Lab) |
| Demo video | <link> |
| Live URL (if still running) | http://18.235.11.146/ (Grafana: /grafana) |

## 0. My variant

| Field | My value | Where it is applied |
|---|---|---|
| theme | Hostel guests | `APP_NAME=hostel-guests` in [k8s/app-config.yaml](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/k8s/app-config.yaml), README title |
| resource_prefix | dv-suanbai-baisultan-0172 | [variables.tf](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/infra/terraform/variables.tf), every k8s name / namespace |
| vpc_cidr | 10.183.0.0/16 | [network.tf](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/infra/terraform/network.tf) (subnets 10.183.1.0/24, 10.183.2.0/24) |
| db_engine | mysql | [k8s/mysql.yaml](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/k8s/mysql.yaml) (MySQL 8.4 StatefulSet) |
| clickhouse_required | no | not deployed |
| cluster | managed-k8s-if-credits → fallback k3s-2-nodes | [compute.tf](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/infra/terraform/compute.tf), [ADR 0001](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/docs/adr/0001-k3s-two-nodes-instead-of-eks.md) |
| logging_stack | loki-alloy | [monitoring/loki-values.yaml](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/monitoring/loki-values.yaml), [alloy-values.yaml](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/monitoring/alloy-values.yaml) |
| password_min_length | 12 | `validate_password.length=12` in mysql.yaml, `PASSWORD_MIN_LENGTH` in app.yaml, CI job |
| password_require_symbol | yes | `validate_password.special_char_count=1`, `PASSWORD_REQUIRE_SYMBOL=true`, CI job |
| hpa_cpu_target | 60 | HPA in [k8s/app.yaml](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/k8s/app.yaml) |
| alert_error_rate_pct | 3 | `HostelGuestsHighErrorRate` in [app-monitoring.yaml](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/monitoring/app-monitoring.yaml) |
| alert_p95_ms | 800 | `HostelGuestsHighLatencyP95` in app-monitoring.yaml |
| backup_cron_utc | 36 3 * * * | [k8s/backup-cronjob.yaml](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/k8s/backup-cronjob.yaml) |
| backup_retention_days | 30 | S3 lifecycle in [storage.tf](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/infra/terraform/storage.tf) |

## 1. Architecture
Diagram: see [README](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/README.md#architecture).

Users reach a single Elastic IP on the k3s **server** node in the public subnet; Traefik routes to two app replicas (one per node). MySQL runs as a StatefulSet pinned to the k3s **agent** node in the private subnet, which has no public IP and only egress through NAT. Images live in ECR, secrets in Secrets Manager, backups in S3; both nodes use the Learner Lab instance profile, so there are no cloud keys anywhere. Prometheus/Grafana/Loki/Alloy run in the cluster; CI runs on GitHub-hosted runners, CD on a self-hosted runner on the server node.

## 2. Linux operations
- Scripts: [ops/backup.sh](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/ops/backup.sh), [ops/restore.sh](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/ops/restore.sh), [ops/healthcheck.sh](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/ops/healthcheck.sh) (all `set -euo pipefail`, usage, non-zero exit)
- Schedule: CronJob `36 3 * * *` UTC — <kubectl get cronjob + job runs>
- VM bootstrap: [userdata/server.sh.tftpl](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/infra/terraform/userdata/server.sh.tftpl), [agent.sh.tftpl](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/infra/terraform/userdata/agent.sh.tftpl)
- Evidence: <evidence/07-db.txt backup run>

## 3. Git workflow
- Branch protection on `main`: PR required, status checks `test`, `gitleaks` — <screenshot>
- PRs: [closed PRs](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/pulls?q=is%3Apr+is%3Aclosed) — 11+ merged. Limitation: all merged on one day (deadline), so this area is partial.
- Releases: v0.1.0, v0.2.0, v1.0.0 — [Releases](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/releases), [CHANGELOG.md](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/CHANGELOG.md)
- gitleaks on full history: CI job `gitleaks` (fetch-depth 0) — <link to run>

## 4. Cloud & network
- VPC/subnets: <terraform output / aws ec2 describe-subnets>
- Firewall rules:

| Rule | Source | Port | Why |
|---|---|---|---|
| server HTTP/HTTPS | 0.0.0.0/0 | 80, 443 | public ingress (Traefik) |
| server k3s API | admin IP /32 | 6443 | kubectl from my laptop only |
| server/agent intra-VPC | 10.183.0.0/16 | all | node-to-node cluster traffic |
| SSH | — | none | SSM Session Manager only |

- DB not public: <nc to 18.235.11.146:3306 times out; MySQL ClusterIP only, agent has no public IP>
- No keys on VMs: <IMDS iam/info shows LabInstanceProfile; no ~/.aws>

## 5. Docker & registry
- [Dockerfile](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/Dockerfile): multi-stage, user `app` (uid 10001); size: <CI "image size" step>
- Registry: <aws ecr describe-images showing :sha and :v1.0.0>

## 6. Orchestration
<kubectl get nodes -o wide; get deploy,svc,ingress,hpa,pvc; HPA before/after; node drain; rolling update + rollback — from evidence/06-orchestration.txt>

## 7. Database: roles, policy, backups
<SHOW GRANTS; app_ro INSERT denied; app_rw DROP denied; weak password rejected (ERROR 1819); check-password endpoint; S3 listing + lifecycle; restore test before/after — from evidence/07-db.txt>

## 8. Secret management
<list-secrets names; secrets-sync; rotation via ops/rotate-app-password.sh + readyz — evidence/08-secrets.txt>. Design: [ADR 0003](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/docs/adr/0003-secrets-from-secrets-manager-via-sync-script.md)

## 9. Security checks (CI gates)

| Gate | Tool | Workflow file | Blocking? |
|---|---|---|---|
| Secrets | gitleaks (full history) | [ci.yml](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/.github/workflows/ci.yml) | yes |
| Image | Trivy, HIGH/CRITICAL | ci.yml | yes |
| Dependencies | pip-audit --strict | ci.yml | yes |
| IaC | trivy config (Terraform, k8s, Dockerfile) | ci.yml | yes |
| Password policy | ops/password-policy-check.sh vs /api/admin/check-password | ci.yml | yes |

- Blocked PR and its fix: PR #4 — `iac-scan` failed (KSV-0014/0118/0109), fixed in the same PR by running MySQL and backup jobs non-root with read-only root fs. <links>
- Accepted exceptions: [.trivyignore](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/.trivyignore) (AVD-AWS-0107, 0104, 0132 with reasons)

## 10. Monitoring
<Prometheus targets; dashboard [JSON](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/monitoring/dashboards/hostel-guests.json) screenshot; alerts list; MySQLDown fired on purpose — evidence/10-monitoring.txt>

## 11. Logging
Loki + Alloy, retention 7 days ([ADR 0002](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/docs/adr/0002-loki-alloy-logging.md)). <request_id query + result — evidence/11-logging.txt>

## 12. CI/CD
- Workflows: [ci.yml](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/.github/workflows/ci.yml), [cd.yml](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/.github/workflows/cd.yml), [observability.yml](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/.github/workflows/observability.yml)
- Runs: <PR run>, <main deploy run>, <v1.0.0 release run with prod approval>
- Rollback: Actions → cd → Run workflow (tag) or `kubectl rollout undo` — <proof>
- Cloud auth: self-hosted runner on the server node using the instance profile (Learner Lab cannot do OIDC); no cloud keys in GitHub.

## 13. Infrastructure as code
- Layout: [infra/terraform/](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/infra/terraform)
- Clean plan after apply: <"No changes.">
- Destroy + apply: <recording / shown at defence>
- State: local, gitignored (`*.tfstate`)
- Learner Lab note: the backup bucket is created through `terraform_data` + AWS CLI because the SCP denies object-lock reads ([ADR 0004](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/docs/adr/0004-backup-strategy.md))

## 14. Decisions (ADRs)

| # | Decision | Alternatives considered | Why |
|---|---|---|---|
| 0001 | k3s on 2 EC2 | EKS, kind/k3d | Learner Lab can't create EKS roles; cost |
| 0002 | Loki + Alloy, 7-day retention | Fluent Bit → CloudWatch | variant; one UI with Grafana |
| 0003 | Secrets Manager + sync script | ESO, sealed secrets | no IRSA in Learner Lab; simple |
| 0004 | nightly mysqldump to S3, 30-day lifecycle | EBS snapshots, binlog PITR | portable, simple restore |

## 15. Cost and teardown
- Estimate: [docs/cost.md](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/docs/cost.md) (~$108/month if left running; ~$3.6 for one day)
- Destroyed: <terraform destroy output + time>

## 16. Reflection
- Hardest: Learner Lab limits (no IAM roles, SCP denying S3 object-lock reads, expiring credentials) and a MySQL init script that silently broke the entrypoint. Solved with instance-profile-only design, a CLI-created bucket and reading container logs from the first start (`kubectl logs --previous`).
- Next with more time: External Secrets Operator, HTTPS with cert-manager, remote Terraform state in S3, PRs spread over several days.
