# CSS4003 · Final Project Report — Hostel guests

_Русская версия: [REPORT.ru.md](REPORT.ru.md)_

| | |
|---|---|
| Student | Suanbai Baisultan |
| Repository | https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform |
| Final commit / tag | `final` (tag on the commit that adds this line; SHA in GitHub → Tags) |
| Track | AWS (Learner Lab) |
| Demo video | https://www.youtube.com/watch?v=vPrPXIsUhz0 |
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
- Schedule: CronJob `dv-suanbai-baisultan-0172-mysql-backup`, schedule `36 3 * * *`, timeZone `Etc/UTC` (`kubectl get cronjob`)
- VM bootstrap: [userdata/server.sh.tftpl](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/infra/terraform/userdata/server.sh.tftpl), [agent.sh.tftpl](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/infra/terraform/userdata/agent.sh.tftpl)
- Evidence: `ops/backup.sh` → `uploaded s3://dv-suanbai-baisultan-0172-backups-…/mysql/campus-20261212T121053Z.sql.gz`; `ops/healthcheck.sh http://18.235.11.146` → `/healthz -> 200`, `/readyz -> 200`.
- First manual backup failed with `2003 Can't connect` (k3s applies the NetworkPolicy for a new pod IP with a delay); fixed in PR #12: the job waits for `mysqladmin ping`.

## 3. Git workflow
- Branch protection on `main`: PR required, status checks `test`, `gitleaks`, no force-push

  ![branch protection](img/branch-protection.png)
- PRs: [closed PRs](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/pulls?q=is%3Apr+is%3Aclosed) — 15 merged. Limitation: all merged on one day (deadline), so this area is partial.
- Releases: v0.1.0, v0.2.0, v1.0.0 — [Releases](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/releases), [CHANGELOG.md](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/CHANGELOG.md)
- gitleaks on full history: CI job `gitleaks` (fetch-depth 0) — [run on main](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/actions/runs/48972820611/job/150627318291), no leaks

## 4. Cloud & network
- VPC `dv-suanbai-baisultan-0172-vpc` 10.183.0.0/16; public 10.183.1.0/24 (server 10.183.1.140, EIP 18.235.11.146); private 10.183.2.0/24 (agent 10.183.2.130, no public IP, egress via NAT)
- Firewall rules:

| Rule | Source | Port | Why |
|---|---|---|---|
| server HTTP/HTTPS | 0.0.0.0/0 | 80, 443 | public ingress (Traefik) |
| server k3s API | admin IP /32 | 6443 | kubectl from my laptop only |
| server/agent intra-VPC | 10.183.0.0/16 | all | node-to-node cluster traffic |
| SSH | — | none | SSM Session Manager only |

- DB not public: `Test-NetConnection 18.235.11.146 -Port 3306` → `TcpTestSucceeded: False`; port 22 → False; agent private IP 10.183.2.130:3306 from the internet → timeout. MySQL Service is ClusterIP + NetworkPolicy.
- No keys on VMs: on both nodes (via SSM) IMDS `iam/info` → `LabInstanceProfile`; IMDSv2 required (IMDSv1 → 401); no `~/.aws` credentials files.

## 5. Docker & registry
- [Dockerfile](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/Dockerfile): multi-stage, user `app` (uid 10001); size: **487 MB** ([CI image step](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/actions/runs/48972820611/job/150627318448)); most of it is the optional S3/GCS/ClickHouse SDKs of the template app; Trivy: no HIGH/CRITICAL
- Registry: ECR `dv-suanbai-baisultan-0172-hostel-guests` (immutable tags, scan on push). `aws ecr describe-images` → one digest `sha256:61e023aa…` tagged with git SHAs (`a447c8b…`, `30bdbec…`, `06179b1…`, `2a7a30e…`, …) and `v1.0.0`: app code did not change between those commits, so the builds were byte-identical, and the release job retags the tested `:sha` image instead of rebuilding. Running in prod: `…/dv-suanbai-baisultan-0172-hostel-guests:v1.0.0` (never `latest`).

## 6. Orchestration
```
NAME                               STATUS  ROLES                 VERSION       INTERNAL-IP
dv-suanbai-baisultan-0172-agent    Ready   <none>                v1.33.5+k3s1  10.183.2.130
dv-suanbai-baisultan-0172-server   Ready   control-plane,master  v1.33.5+k3s1  10.183.1.140
```
- Deployment `dv-suanbai-baisultan-0172-app` 2/2 (one pod per node), limits + liveness `/healthz` + readiness `/readyz`, Service + Traefik Ingress, MySQL StatefulSet + 5Gi PVC (local-path), NetworkPolicy.
- **HPA at 60 %**: 50 concurrent clients for 3 min, 21 424 requests (21 419 × 200). CPU `4%/60%` → `234%/60%` → `83%/60%`; replicas 2 → 4 → 6 (`SuccessfulRescale` events).
- **Node failure drill**: `kubectl drain dv-suanbai-baisultan-0172-agent` → app pods rescheduled to the server node. MySQL is pinned to the private agent node, so it was Pending during the drain and the app returned 503 for ~23 s (readiness depends on the DB, see note). After `uncordon` everything returned 200.
- **Rolling update + rollback with zero errors**: under load (2 171 requests in 90 s, all 200) `kubectl rollout undo --to-revision=3` (image `:06179b1`) → health 200/200 → `ops/deploy.sh <ecr> 2a7a30e` back. (Both revisions had the same app code, so the rollback proves the mechanism and zero-error rollout, not a visible behaviour change.)
- Note: readiness on `/readyz` takes pods out of the Service when the DB is down; an honest trade-off (no traffic to pods that can't serve), documented here.

## 7. Database: roles, policy, backups
- MySQL 8.4.6, StatefulSet on the private agent node.
- Grants: `admin` ALL on `campus.*`; `app_rw` SELECT, INSERT, UPDATE, DELETE, CREATE, INDEX, ALTER on `campus.*`; `app_ro` SELECT on `campus.*`.
- Least privilege: `app_ro` INSERT → `ERROR 1142 (42000): INSERT command denied`; `app_rw` DROP TABLE → `ERROR 1142`; `app_rw` SELECT on `mysql.user` → `ERROR 1142`.
- Policy in DB: `validate_password.length=12`, `policy=MEDIUM`, `special_char_count=1`; `CREATE USER … 'short1'` → `ERROR 1819`; password without a symbol → `ERROR 1819`.
- Policy via endpoint: `/api/admin/check-password` short → `ok:false`, no symbol → `ok:false`, `G00d-Passw0rd!x` → `ok:true`.
- Backups: `mysql/campus-20261212T121053Z.sql.gz` in S3; lifecycle rule `expire-backups-after-30-days` (prefix `mysql/`, 30 days).
- Restore test: 4 guests → `DELETE FROM items` → `[]` → `ops/restore.sh` → all 4 guests back.
- ClickHouse: not required by the variant.

## 8. Secret management
- 6 secrets `dv-suanbai-baisultan-0172/*` in Secrets Manager (mysql root/admin/app-rw/app-ro, app-secret-key, grafana-admin); values generated by `ops/secrets-init.sh`, never printed.
- Delivered by `ops/secrets-sync.sh` into k8s Secrets, mounted as files (`*_FILE`).
- Rotation: `ops/rotate-app-password.sh` — `LastChangedDate` 16:46 → 17:14, app restarted, `/readyz` → `{"ready":true}`, all guests still there.
- Nothing in git/images: gitleaks (full history) green; image runs as non-root and contains no secrets (Trivy).. Design: [ADR 0003](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/docs/adr/0003-secrets-from-secrets-manager-via-sync-script.md)

## 9. Security checks (CI gates)

| Gate | Tool | Workflow file | Blocking? |
|---|---|---|---|
| Secrets | gitleaks (full history) | [ci.yml](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/.github/workflows/ci.yml) | yes |
| Image | Trivy, HIGH/CRITICAL | ci.yml | yes |
| Dependencies | pip-audit --strict | ci.yml | yes |
| IaC | trivy config (Terraform, k8s, Dockerfile) | ci.yml | yes |
| Password policy | ops/password-policy-check.sh vs /api/admin/check-password | ci.yml | yes |

- Blocked PR and its fix: PR #4 — `iac-scan` failed (KSV-0014/0118/0109), fixed in the same PR by running MySQL and backup jobs non-root with read-only root fs. [PR #4](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/pull/4)
- Accepted exceptions: [.trivyignore](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/.trivyignore) (AVD-AWS-0107, 0104, 0132 with reasons)

## 10. Monitoring
- Prometheus scrapes the app ServiceMonitor, node-exporter and mysqld-exporter. Dashboard [JSON](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/monitoring/dashboards/hostel-guests.json)

  ![RED panels](img/grafana-red.png)

  ![nodes, restarts, MySQL up — the MySQLDown drill is the dip at ~12:23–12:30](img/grafana-nodes-mysql.png)

  ![MySQL connections, HPA replicas 2→6 during the load test, hostel guests in DB](img/grafana-hpa-items.png)

- Alerts: `HostelGuestsHighErrorRate` (> 3 %), `HostelGuestsHighLatencyP95` (> 800 ms), `HostelGuestsMySQLDown`, `HostelGuestsPodRestarting`, `HostelGuestsDiskAlmostFull`.
- Fired on purpose: `kubectl scale sts …-mysql --replicas=0` → `mysql_up=0`, MySQLDown pending after 30 s, **firing after 75 s** (Alertmanager: critical "MySQL is down"); after ~165 s **HostelGuestsHighErrorRate firing** ("5xx error rate above 3%"). Scale back to 1 → resolved, `/readyz` 200.

## 11. Logging
Loki + Alloy, retention 7 days ([ADR 0002](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/docs/adr/0002-loki-alloy-logging.md)). `curl -si http://18.235.11.146/api/items` → `x-request-id: 7d23e63ede47405e`; Loki `{namespace="dv-suanbai-baisultan-0172"} |= "7d23e63ede47405e"` → one JSON line (pod `…-app-…-269n2`, `GET /api/items`, `200`, 5.7 ms). `| json | request_id="7d23e63ede47405e"` finds the same line.

## 12. CI/CD
- Workflows: [ci.yml](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/.github/workflows/ci.yml), [cd.yml](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/.github/workflows/cd.yml), [observability.yml](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/.github/workflows/observability.yml)
- Release: tag `v1.0.0` → [cd run](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/actions/runs/48976099315) waited for approval in `prod`, approved, deployed `:v1.0.0`, smoke test `/healthz 200`, `/readyz 200`.
- Runs: [Actions](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/actions) — `ci` on every PR, `cd` on merge to main (build → push `:sha` → deploy → smoke test), `cd` release `v1.0.0` waiting for approval in `prod`
- Rollback: `kubectl rollout undo` (shown above, zero errors) or Actions → cd → Run workflow with a tag
- Cloud auth: self-hosted runner on the server node using the instance profile (Learner Lab cannot do OIDC); no cloud keys in GitHub.

## 13. Infrastructure as code
- Layout: [infra/terraform/](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/infra/terraform)
- Clean plan after apply: `terraform validate` Success, `fmt` ok, `terraform plan` → **No changes.**
- Destroy + apply: full `apply` from an empty account was done on 2026-12-12 (see PR history #3, #8); `destroy` is run after the defence recording (section 15)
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
- Destroyed: `terraform destroy` runs right after the final tag; output is kept in `evidence/terraform-destroy.txt`

## 16. Reflection
- Hardest: Learner Lab limits (no IAM roles, SCP denying S3 object-lock reads, expiring credentials) and a MySQL init script that silently broke the entrypoint. Solved with instance-profile-only design, a CLI-created bucket and reading container logs from the first start (`kubectl logs --previous`).
- Next with more time: External Secrets Operator, HTTPS with cert-manager, remote Terraform state in S3, PRs spread over several days.
