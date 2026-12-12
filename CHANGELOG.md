# Changelog

All notable changes. Format: [Keep a Changelog](https://keepachangelog.com/), versions: [SemVer](https://semver.org/).

## [Unreleased]

## [1.0.0] - 2026-12-12
### Added
- CD on the self-hosted runner: `:sha` deploys from `main`, semver release behind `prod` approval, rollback workflow.
- Monitoring (Prometheus, Grafana RED dashboard, 5 alerts incl. 5xx > 3 % and p95 > 800 ms) and logging (Loki + Alloy).
- README architecture, deploy and rollback docs, ADRs 0001–0004, runbook.

## [0.2.0] - 2026-12-12
### Added
- Terraform: VPC 10.183.0.0/16, public/private subnets, k3s server + agent, ECR, S3 backups (30-day lifecycle), Secrets Manager placeholders.
- Kubernetes: app Deployment, HPA 60 %, MySQL StatefulSet with roles and password policy, backup CronJob `36 3 * * *`.
- Ops scripts: backup, restore, healthcheck, secrets sync, rotation, deploy.

## [0.1.0] - 2026-12-12
### Added
- Hostel guests theme and variant table.
- Password policy: min 12 characters, symbol required.
- CI security gates: gitleaks, Trivy, pip-audit, IaC scan, password-policy check.
