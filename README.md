# Hostel guests — `dv-suanbai-baisultan-0172-campus-platform`

CSS4003 DevOps 2 final project: the template's `campus-app` deployed and operated
as a **hostel guests** service (each item is a guest record: name, room, stay dates),
on AWS with Kubernetes, Terraform, CI/CD, monitoring and central logging.

## Variant

| Field | Value | Where it is applied |
|---|---|---|
| Theme | Hostel guests | `APP_NAME=hostel-guests`, README |
| Resource prefix | `dv-suanbai-baisultan-0172` | every cloud and Kubernetes resource name |
| VPC CIDR | `10.183.0.0/16` | Terraform VPC and subnets |
| Database engine | MySQL (self-hosted) | StatefulSet, `app/sql/mysql_roles.sql` |
| ClickHouse | no | not deployed |
| Cluster | managed-k8s-if-credits → **fallback k3s-2-nodes** (Learner Lab: no EKS) | `infra/terraform/compute.tf`, [ADR 0001](docs/adr/0001-k3s-two-nodes-instead-of-eks.md) |
| Logging stack | loki-alloy | Grafana Loki + Grafana Alloy |
| Password min length | 12 | MySQL `validate_password.length`, `PASSWORD_MIN_LENGTH`, CI check |
| Password symbol required | yes | `validate_password.special_char_count=1`, `PASSWORD_REQUIRE_SYMBOL`, CI check |
| HPA CPU target | 60 % | HorizontalPodAutoscaler |
| Alert: 5xx error rate | > 3 % | Prometheus alert rule |
| Alert: p95 latency | > 800 ms | Prometheus alert rule |
| Backup schedule (UTC) | `36 3 * * *` | backup CronJob |
| Backup retention | 30 days | S3 lifecycle rule on the backup bucket |

## Architecture

```mermaid
flowchart LR
  user((Users)) -->|HTTP 80/443| eip[Elastic IP]
  subgraph VPC["VPC dv-suanbai-baisultan-0172-vpc 10.183.0.0/16"]
    subgraph PUB["public subnet 10.183.1.0/24"]
      eip --> server["k3s server EC2<br/>Traefik ingress<br/>app pods, Prometheus, Grafana, Loki, Alloy<br/>GitHub runner"]
      nat[NAT gateway]
    end
    subgraph PRIV["private subnet 10.183.2.0/24 (no inbound from internet)"]
      agent["k3s agent EC2<br/>MySQL StatefulSet + PVC<br/>app pods"]
    end
    server <-->|cluster traffic| agent
    agent --> nat
  end
  server -->|instance profile| ecr[(ECR<br/>:sha / :semver)]
  server & agent -->|instance profile| sm[(Secrets Manager)]
  agent -->|backup 36 3 * * * UTC| s3[(S3 backups<br/>30-day lifecycle)]
  gh[GitHub Actions CI] -. PR checks .-> gh
  gh -->|jobs| server
```

- Only the Traefik ingress (80/443) is public; the k3s API (6443) is open to the admin IP only; **no SSH** (SSM Session Manager).
- MySQL runs on the private node behind a ClusterIP Service and a NetworkPolicy; it has no public address.
- No cloud keys on any VM, pod or in GitHub: nodes use `LabInstanceProfile`, CD runs on a self-hosted runner on the server node.

## Repository layout

| Path | What |
|---|---|
| `infra/terraform/` | VPC, subnets, NAT, security groups, 2 EC2 (k3s), ECR, S3 + lifecycle, Secrets Manager placeholders |
| `k8s/` | Kustomize: app Deployment/Service/Ingress/HPA, MySQL StatefulSet, backup CronJob |
| `monitoring/` | kube-prometheus-stack, Loki, Alloy, MySQL exporter values, alert rules, Grafana dashboard JSON |
| `ops/` | `backup.sh`, `restore.sh`, `healthcheck.sh`, `secrets-*.sh`, `deploy.sh`, `setup-runner.sh`, … |
| `.github/workflows/` | `ci.yml` (lint, tests, build, security gates, terraform validate), `cd.yml` (deploy, release, rollback) |
| `docs/adr/` | architecture decisions |
| `docs/RUNBOOK.md` | every demo for the report and the defence, command by command |

## Deploy from zero (AWS Learner Lab)

Needs `aws`, `terraform`, `kubectl`, `helm`. Put the Learner Lab credentials (AWS Details → AWS CLI) in `~/.aws/credentials`.

```bash
cd infra/terraform
cp terraform.tfvars.example terraform.tfvars        # admin_cidr = "<your ip>/32"
terraform init && terraform apply
cd ../..
ops/secrets-init.sh                                 # random values into Secrets Manager
ops/get-kubeconfig.sh && export KUBECONFIG=~/.kube/hostel-guests.yaml
kubectl get nodes                                   # 2 nodes Ready
ops/secrets-sync.sh                                 # Secrets Manager -> k8s Secrets
ops/setup-runner.sh <runner-registration-token>     # self-hosted runner for CD
git commit --allow-empty -m "chore: trigger deploy" # or merge any PR: CD builds, pushes, deploys
gh workflow run observability   # or Actions -> observability -> Run: Prometheus, Grafana, Loki, Alloy, alerts (helm runs on the node)
ops/healthcheck.sh http://$(terraform -chdir=infra/terraform output -raw server_public_ip)
```

App: `http://<server_public_ip>/`, Grafana: `http://<server_public_ip>/grafana`.

## Release and rollback

- Release: `git tag v1.0.0 && git push origin v1.0.0` → `cd` workflow waits for approval in the `prod` Environment → deploys `:v1.0.0`.
- Rollback (one workflow run): Actions → `cd` → **Run workflow** → `tag = <previous tag or sha>`.
- Rollback (one command): `kubectl -n dv-suanbai-baisultan-0172 rollout undo deploy/dv-suanbai-baisultan-0172-app`.

## Troubleshooting: the app is down

```bash
ops/healthcheck.sh http://<ip>                       # which probe fails
kubectl -n dv-suanbai-baisultan-0172 get pods -o wide
kubectl -n dv-suanbai-baisultan-0172 describe pod <pod>   # events: image pull, probes, OOM
kubectl -n dv-suanbai-baisultan-0172 logs deploy/dv-suanbai-baisultan-0172-app --tail=50
kubectl -n dv-suanbai-baisultan-0172 logs dv-suanbai-baisultan-0172-mysql-0
aws ssm start-session --target <instance-id>         # on the node:
  sudo journalctl -u k3s -n 100 ; sudo ss -tlnp ; curl -s localhost/healthz
```

## Teardown

`terraform -chdir=infra/terraform destroy` removes everything (bucket and ECR have `force_destroy`).

## Links

- Demo video: <add link>
- Cost estimate: [docs/cost.md](docs/cost.md)
- Decisions: [docs/adr/](docs/adr/)

---

A small, production-shaped web service that you **deploy and operate** for your
final project. The app is done for you, already observable and configurable.
Your job is everything around it: infrastructure, containers, orchestration,
CI/CD, secrets, monitoring, logging, security and the database.

Click **Use this template** to create your own repository (public, so it works
as a portfolio). Read your course's final-project assignment for the exact
requirements and your personal variant.

## What the app does

- Stores **items** (title, description) in a relational database:
  **PostgreSQL** or **MySQL**.
- Stores **attachments** in object storage: a local folder, **Amazon S3** or
  **Google Cloud Storage**.
- Optionally records every write as an event in **ClickHouse** (analytics).
- Exposes **health checks**, **Prometheus metrics** and **JSON logs**.
- Has a **password policy checker** you can use in your security checks.

## Run it locally (5 minutes)

You need Docker with Compose.

```bash
cp .env.example .env            # edit the values; never commit .env
docker compose up --build       # app + PostgreSQL
curl localhost:8000/readyz      # {"ready":true,...}
curl -X POST localhost:8000/api/items -H 'content-type: application/json' -d '{"title":"hello"}'
```

Other local setups:

```bash
# MySQL instead of PostgreSQL: switch DB_URL in .env to the mysql line, then
docker compose --profile mysql up --build
# ClickHouse analytics: uncomment CLICKHOUSE_URL in .env, then
docker compose --profile clickhouse up --build
# Prometheus (:9090) + Grafana (:3000, admin / GRAFANA_ADMIN_PASSWORD) with a ready dashboard
docker compose --profile monitoring up --build
# Port already taken on your machine? APP_PORT=8080 GRAFANA_PORT=3300 docker compose ...
```

Run the tests and the linter without Docker:

```bash
make venv && make test && make lint
```

## Configuration (environment variables)

Every setting is an environment variable. **Any secret can instead be read from
a file**: set `NAME_FILE=/path/to/file` (this is how Kubernetes and Docker
secrets are mounted).

| Variable | Required | Example / default | Meaning |
|---|---|---|---|
| `SECRET_KEY` | **yes** | 48 random chars | App secret. The app refuses to start if it's missing or shorter than 32 characters. |
| `DB_URL` | **yes** | `postgresql+psycopg://app_rw:${DB_PASSWORD}@db:5432/campus` | Database. Use `mysql+pymysql://...` for MySQL. |
| `DB_PASSWORD` | if `DB_URL` has `${DB_PASSWORD}` | from your secret manager | Filled into `DB_URL` and URL-encoded by the app. |
| `CLICKHOUSE_URL` | no | `clickhouse://analytics:PW@clickhouse:8123/campus` | Enables the ClickHouse events table. |
| `STORAGE_BACKEND` | no | `local` · `s3` · `gcs` | Where attachments go. |
| `BUCKET` | for s3/gcs | `ivanov-230103-files` | Bucket name (or a folder for `local`). |
| `APP_NAME` | no | `campus-app` | Shown on the home page. |
| `APP_OWNER` | no | `Ivanov Ivan (230103001)` | **Put your name and ID here.** Shown on `/` and `/info`. |
| `APP_VERSION`, `GIT_SHA` | no | set by your CI | Shown on `/info`; useful to prove which release is running. |
| `LOG_LEVEL`, `LOG_FORMAT` | no | `INFO`, `json` | Logging. Keep JSON in production. |
| `PASSWORD_MIN_LENGTH` | no | `12` | Used by the password checker. |
| `PASSWORD_REQUIRE_SYMBOL` | no | `true` | Password checker requires a punctuation symbol. |

Cloud credentials are **not** configured here. boto3 (AWS) and
google-cloud-storage (GCP) use their default credential chains: an instance
role or service account in the cloud, `AWS_ENDPOINT_URL` for local emulators.
Never put access keys in the image, the repo or `.env` files you commit.

## Endpoints

| Method & path | What it does |
|---|---|
| `GET /` | HTML page with app name, owner, version and the host that served it |
| `GET /info` | JSON: version, git sha, hostname, db engine, storage backend |
| `GET /healthz` | Liveness: the process is up (no dependencies checked) |
| `GET /readyz` | Readiness: database and storage reachable, else **503** |
| `GET /metrics` | Prometheus: `http_requests_total`, `http_request_duration_seconds`, `items_total`, `db_up` |
| `GET/POST /api/items` | List (with `limit`, `offset`) / create items |
| `GET/PUT/DELETE /api/items/{id}` | Read / update / delete one item |
| `POST/GET /api/items/{id}/attachment` | Upload / download a file (multipart field `file`, max 10 MB) |
| `POST /api/admin/check-password` | `{"password": "..."}` → which policy rules pass |

Interactive API docs: `http://localhost:8000/docs`.

## What's in the repo

```
app/                 the service (FastAPI, SQLAlchemy, prometheus-client)
app/sql/             EXAMPLE least-privilege roles for PostgreSQL / MySQL, ClickHouse DDL
tests/               pytest suite (uses SQLite, no services needed)
Dockerfile           multi-stage, non-root, with HEALTHCHECK
compose.yaml         LOCAL development only
deploy/local/        Prometheus + Grafana config for the local monitoring profile
.github/workflows/   ci.yml: lint + tests only
```

## What is deliberately left for you

The template stops at "runs on my laptop". Your project adds, depending on your
course and variant:

- **Infrastructure as code** (Terraform) for your cloud: AWS **or** GCP.
- **Networking**: your own VPC, subnets and firewall rules; the database is
  never reachable from the internet.
- **Orchestration**: Kubernetes manifests or a Helm chart (Deployment,
  Service, Ingress, probes using `/healthz` and `/readyz`, resource limits,
  autoscaling), or the platform your variant requires.
- **Database**: your own PostgreSQL / MySQL (and ClickHouse if your variant
  has it) with separate roles (`admin`, `app_rw`, `app_ro`), a password policy
  and backups. Start from `app/sql/`, then harden it.
- **Secrets**: a cloud secret manager (AWS Secrets Manager / SSM Parameter
  Store, or GCP Secret Manager), delivered to the app as env vars or files.
- **CI/CD**: extend `ci.yml` with image build, security checks (secret scan,
  image scan, dependency audit, password policy), push to a registry, deploy
  and rollback.
- **Monitoring and logging**: scrape `/metrics`, dashboards, alert rules,
  central collection of the JSON logs.

Keep the app code mostly as it is: you're graded on how you build, ship, secure
and run it, not on new features.
