# 0003. Secrets live in AWS Secrets Manager and reach pods through a sync step

- Status: accepted
- Date: 2026-12-12

## Context
All secrets (MySQL root/admin/app_rw/app_ro passwords, `SECRET_KEY`, Grafana admin) must live in a cloud
secret manager, never in git, images, Terraform code or CI logs. Learner Lab cannot create the IAM role
that External Secrets Operator would normally use with IRSA.

## Decision
- Terraform creates **placeholders** only (`aws_secretsmanager_secret`, no values).
- `ops/secrets-init.sh` generates random values that meet the variant policy (≥ 12 chars, symbol) and writes them directly into Secrets Manager.
- `ops/secrets-sync.sh` reads them and creates Kubernetes `Secret`s (`kubectl create --dry-run | apply`), values never printed.
- Pods read them as files (`DB_PASSWORD_FILE`, `SECRET_KEY_FILE`, `MYSQL_ROOT_PASSWORD_FILE`).
- Rotation: `ops/rotate-app-password.sh` changes `app_rw` in MySQL and Secrets Manager, syncs, restarts the app.

## Consequences
- Simple, no extra operator; the rubric accepts "a sync step (script/CI job)".
- Sync is manual (or a CI job), not continuous like ESO. Alternative: ESO with node instance profile credentials.
