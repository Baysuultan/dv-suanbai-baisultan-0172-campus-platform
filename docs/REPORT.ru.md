# CSS4003 · Отчёт по финальному проекту — Hostel guests

_English version: [REPORT.md](REPORT.md)_

| | |
|---|---|
| Студент | Suanbai Baisultan |
| Репозиторий | https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform |
| Финальный коммит / тег | `final` (тег на коммите с этой строкой; SHA в GitHub → Tags) |
| Облако | AWS (Learner Lab) |
| Демо-видео | https://www.youtube.com/watch?v=vPrPXIsUhz0 |
| Адрес (пока работает) | http://18.235.11.146/ (Grafana: /grafana) |

## 0. Мой вариант

| Поле | Значение | Где применено |
|---|---|---|
| theme | Hostel guests | `APP_NAME=hostel-guests` в [k8s/app-config.yaml](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/k8s/app-config.yaml), заголовок README |
| resource_prefix | dv-suanbai-baisultan-0172 | [variables.tf](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/infra/terraform/variables.tf), все имена и namespace в k8s |
| vpc_cidr | 10.183.0.0/16 | [network.tf](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/infra/terraform/network.tf) (подсети 10.183.1.0/24, 10.183.2.0/24) |
| db_engine | mysql | [k8s/mysql.yaml](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/k8s/mysql.yaml) (StatefulSet MySQL 8.4) |
| clickhouse_required | no | не разворачивается |
| cluster | managed-k8s-if-credits → запасной вариант k3s-2-nodes | [compute.tf](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/infra/terraform/compute.tf), [ADR 0001](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/docs/adr/0001-k3s-two-nodes-instead-of-eks.md) |
| logging_stack | loki-alloy | [monitoring/loki-values.yaml](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/monitoring/loki-values.yaml), [alloy-values.yaml](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/monitoring/alloy-values.yaml) |
| password_min_length | 12 | `validate_password.length=12` в mysql.yaml, `PASSWORD_MIN_LENGTH` в app.yaml, CI |
| password_require_symbol | yes | `validate_password.special_char_count=1`, `PASSWORD_REQUIRE_SYMBOL=true`, CI |
| hpa_cpu_target | 60 | HPA в [k8s/app.yaml](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/k8s/app.yaml) |
| alert_error_rate_pct | 3 | `HostelGuestsHighErrorRate` в [app-monitoring.yaml](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/monitoring/app-monitoring.yaml) |
| alert_p95_ms | 800 | `HostelGuestsHighLatencyP95` в app-monitoring.yaml |
| backup_cron_utc | 36 3 * * * | [k8s/backup-cronjob.yaml](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/k8s/backup-cronjob.yaml) |
| backup_retention_days | 30 | S3 lifecycle в [storage.tf](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/infra/terraform/storage.tf) |

## 1. Архитектура
Схема: см. [README](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/README.md#architecture).

Пользователи приходят на один Elastic IP ноды k3s **server** в публичной подсети; Traefik направляет трафик на две реплики приложения (по одной на ноду). MySQL работает как StatefulSet, закреплённый за нодой k3s **agent** в приватной подсети: у неё нет публичного IP, выход в интернет только через NAT. Образы хранятся в ECR, секреты в Secrets Manager, бэкапы в S3; обе ноды используют instance profile Learner Lab, поэтому облачных ключей нигде нет. Prometheus/Grafana/Loki/Alloy работают в кластере; CI идёт на раннерах GitHub, CD на self-hosted раннере на ноде server.

## 2. Работа с Linux
- Скрипты: [ops/backup.sh](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/ops/backup.sh), [ops/restore.sh](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/ops/restore.sh), [ops/healthcheck.sh](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/ops/healthcheck.sh) (везде `set -euo pipefail`, usage, ненулевой код выхода при ошибке)
- Расписание: CronJob `dv-suanbai-baisultan-0172-mysql-backup`, `36 3 * * *`, timeZone `Etc/UTC` (`kubectl get cronjob`)
- Начальная настройка VM: [userdata/server.sh.tftpl](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/infra/terraform/userdata/server.sh.tftpl), [agent.sh.tftpl](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/infra/terraform/userdata/agent.sh.tftpl)
- Доказательства: `ops/backup.sh` → `uploaded s3://dv-suanbai-baisultan-0172-backups-…/mysql/campus-20261212T121053Z.sql.gz`; `ops/healthcheck.sh http://18.235.11.146` → `/healthz -> 200`, `/readyz -> 200`.
- Первый ручной бэкап упал с `2003 Can't connect` (k3s применяет NetworkPolicy к IP нового пода с задержкой); исправлено в PR #12: задача ждёт `mysqladmin ping`.

## 3. Git workflow
- Защита ветки `main`: обязателен PR, проверки `test`, `gitleaks`, force-push запрещён

  ![branch protection](img/branch-protection.png)
- PR: [закрытые PR](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/pulls?q=is%3Apr+is%3Aclosed): 15 смерженных. Ограничение: все смержены за один день (дедлайн), поэтому этот пункт выполнен частично.
- Релизы: v0.1.0, v0.2.0, v1.0.0 ([Releases](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/releases), [CHANGELOG.md](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/CHANGELOG.md))
- gitleaks по всей истории: CI job `gitleaks` (fetch-depth 0), [запуск на main](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/actions/runs/48972820611/job/150627318291), утечек нет

## 4. Облако и сеть
- VPC `dv-suanbai-baisultan-0172-vpc` 10.183.0.0/16; публичная подсеть 10.183.1.0/24 (server 10.183.1.140, EIP 18.235.11.146); приватная 10.183.2.0/24 (agent 10.183.2.130, без публичного IP, выход через NAT)
- Правила firewall:

| Правило | Источник | Порт | Зачем |
|---|---|---|---|
| server HTTP/HTTPS | 0.0.0.0/0 | 80, 443 | публичный вход (Traefik) |
| server k3s API | IP админа /32 | 6443 | kubectl только с моего ноутбука |
| server/agent внутри VPC | 10.183.0.0/16 | все | трафик между нодами кластера |
| SSH | — | нет | только SSM Session Manager |

- База не публичная: `Test-NetConnection 18.235.11.146 -Port 3306` → `TcpTestSucceeded: False`; порт 22 → False; приватный IP агента 10.183.2.130:3306 из интернета → timeout. Сервис MySQL типа ClusterIP + NetworkPolicy.
- Нет ключей на VM: на обеих нодах (через SSM) IMDS `iam/info` → `LabInstanceProfile`; обязателен IMDSv2 (IMDSv1 → 401); файлов `~/.aws` нет.

## 5. Docker и registry
- [Dockerfile](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/Dockerfile): multi-stage, пользователь `app` (uid 10001); размер **487 МБ** ([шаг image в CI](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/actions/runs/48972820611/job/150627318448)); большую часть занимают необязательные SDK S3/GCS/ClickHouse из шаблонного приложения; Trivy: нет HIGH/CRITICAL
- Registry: ECR `dv-suanbai-baisultan-0172-hostel-guests` (неизменяемые теги, сканирование при push). `aws ecr describe-images` → один digest `sha256:61e023aa…` с тегами git SHA (`a447c8b…`, `30bdbec…`, `06179b1…`, `2a7a30e…`, …) и `v1.0.0`: код приложения между этими коммитами не менялся, сборки байт-в-байт одинаковые, а release-задача перетегирует проверенный образ `:sha`, а не собирает заново. В проде: `…/dv-suanbai-baisultan-0172-hostel-guests:v1.0.0` (никогда не `latest`).

## 6. Оркестрация
```
NAME                               STATUS  ROLES                 VERSION       INTERNAL-IP
dv-suanbai-baisultan-0172-agent    Ready   <none>                v1.33.5+k3s1  10.183.2.130
dv-suanbai-baisultan-0172-server   Ready   control-plane,master  v1.33.5+k3s1  10.183.1.140
```
- Deployment `dv-suanbai-baisultan-0172-app` 2/2 (по поду на ноду), limits + liveness `/healthz` + readiness `/readyz`, Service + Traefik Ingress, MySQL StatefulSet + PVC 5Gi (local-path), NetworkPolicy.
- **HPA на 60 %**: 50 параллельных клиентов 3 минуты, 21 424 запроса (21 419 × 200). CPU `4%/60%` → `234%/60%` → `83%/60%`; реплики 2 → 4 → 6 (события `SuccessfulRescale`).
- **Отказ ноды**: `kubectl drain dv-suanbai-baisultan-0172-agent` → поды приложения переехали на server. MySQL закреплён за приватной нодой agent, поэтому во время drain был в Pending, и приложение ~23 с отвечало 503 (readiness зависит от БД, см. примечание). После `uncordon` всё снова отвечало 200.
- **Rolling update + откат без ошибок**: под нагрузкой (2 171 запрос за 90 с, все 200) `kubectl rollout undo --to-revision=3` (образ `:06179b1`) → health 200/200 → `ops/deploy.sh <ecr> 2a7a30e` обратно. (В обеих ревизиях одинаковый код, поэтому откат доказывает механизм и rollout без ошибок, а не видимое изменение поведения.)
- Примечание: readiness на `/readyz` убирает поды из Service, когда БД недоступна. Это осознанный компромисс (не слать трафик подам, которые не могут его обслужить).

## 7. База данных: роли, политика, бэкапы
- MySQL 8.4.6, StatefulSet на приватной ноде agent.
- Права: `admin` ALL на `campus.*`; `app_rw` SELECT, INSERT, UPDATE, DELETE, CREATE, INDEX, ALTER на `campus.*`; `app_ro` SELECT на `campus.*`.
- Минимальные привилегии: `app_ro` INSERT → `ERROR 1142 (42000): INSERT command denied`; `app_rw` DROP TABLE → `ERROR 1142`; `app_rw` SELECT из `mysql.user` → `ERROR 1142`.
- Политика в БД: `validate_password.length=12`, `policy=MEDIUM`, `special_char_count=1`; `CREATE USER … 'short1'` → `ERROR 1819`; пароль без символа → `ERROR 1819`.
- Политика через endpoint: `/api/admin/check-password` короткий → `ok:false`, без символа → `ok:false`, `G00d-Passw0rd!x` → `ok:true`.
- Бэкапы: `mysql/campus-20261212T121053Z.sql.gz` в S3; lifecycle-правило `expire-backups-after-30-days` (префикс `mysql/`, 30 дней).
- Проверка restore: 4 гостя → `DELETE FROM items` → `[]` → `ops/restore.sh` → все 4 гостя на месте.
- ClickHouse: по варианту не нужен.

## 8. Управление секретами
- 6 секретов `dv-suanbai-baisultan-0172/*` в Secrets Manager (mysql root/admin/app-rw/app-ro, app-secret-key, grafana-admin); значения генерирует `ops/secrets-init.sh`, нигде не выводятся.
- Доставка: `ops/secrets-sync.sh` в k8s Secrets, монтируются как файлы (`*_FILE`).
- Ротация: `ops/rotate-app-password.sh`: `LastChangedDate` 16:46 → 17:14, приложение перезапущено, `/readyz` → `{"ready":true}`, все гости на месте.
- Ничего нет в git и образах: gitleaks (вся история) зелёный; образ запускается не от root и не содержит секретов (Trivy). Решение: [ADR 0003](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/docs/adr/0003-secrets-from-secrets-manager-via-sync-script.md)

## 9. Проверки безопасности (CI gates)

| Проверка | Инструмент | Workflow | Блокирует? |
|---|---|---|---|
| Секреты | gitleaks (вся история) | [ci.yml](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/.github/workflows/ci.yml) | да |
| Образ | Trivy, HIGH/CRITICAL | ci.yml | да |
| Зависимости | pip-audit --strict | ci.yml | да |
| IaC | trivy config (Terraform, k8s, Dockerfile) | ci.yml | да |
| Политика паролей | ops/password-policy-check.sh против /api/admin/check-password | ci.yml | да |

- Заблокированный PR и исправление: в PR #4 упал `iac-scan` (KSV-0014/0118/0109); исправлено в том же PR: MySQL и задача бэкапа работают не от root с read-only корневой ФС. [PR #4](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/pull/4)
- Принятые исключения: [.trivyignore](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/.trivyignore) (AVD-AWS-0107, 0104, 0132 с объяснением)

## 10. Мониторинг
- Prometheus собирает метрики приложения (ServiceMonitor), node-exporter и mysqld-exporter. Дашборд: [JSON](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/monitoring/dashboards/hostel-guests.json)

  ![RED-панели](img/grafana-red.png)

  ![ноды, рестарты, MySQL up; учебный MySQLDown виден как провал около 12:23–12:30](img/grafana-nodes-mysql.png)

  ![соединения MySQL, реплики HPA 2→6 во время нагрузки, гости в БД](img/grafana-hpa-items.png)

- Алерты: `HostelGuestsHighErrorRate` (> 3 %), `HostelGuestsHighLatencyP95` (> 800 мс), `HostelGuestsMySQLDown`, `HostelGuestsPodRestarting`, `HostelGuestsDiskAlmostFull`.
- Вызваны намеренно: `kubectl scale sts …-mysql --replicas=0` → `mysql_up=0`, MySQLDown в pending через 30 с, **firing через 75 с** (Alertmanager: critical "MySQL is down"); через ~165 с **HostelGuestsHighErrorRate firing** ("5xx error rate above 3%"). Возврат на 1 реплику → resolved, `/readyz` 200.

## 11. Логирование
Loki + Alloy, хранение 7 дней ([ADR 0002](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/docs/adr/0002-loki-alloy-logging.md)). `curl -si http://18.235.11.146/api/items` → `x-request-id: 7d23e63ede47405e`; в Loki `{namespace="dv-suanbai-baisultan-0172"} |= "7d23e63ede47405e"` → одна JSON-строка (под `…-app-…-269n2`, `GET /api/items`, `200`, 5,7 мс). `| json | request_id="7d23e63ede47405e"` находит ту же строку.

## 12. CI/CD
- Workflows: [ci.yml](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/.github/workflows/ci.yml), [cd.yml](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/.github/workflows/cd.yml), [observability.yml](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/.github/workflows/observability.yml)
- Релиз: тег `v1.0.0` → [запуск cd](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/actions/runs/48976099315) ждал approval в окружении `prod`, одобрен, задеплоен `:v1.0.0`, smoke-тест `/healthz 200`, `/readyz 200`.
- Запуски: [Actions](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/actions): `ci` на каждый PR, `cd` при merge в main (build → push `:sha` → deploy → smoke test), `cd` release `v1.0.0` с approval в `prod`
- Откат: `kubectl rollout undo` (показан выше, без ошибок) или Actions → cd → Run workflow с тегом
- Доступ к облаку: self-hosted раннер на ноде server через instance profile (в Learner Lab нет OIDC); облачных ключей в GitHub нет.

## 13. Инфраструктура как код
- Структура: [infra/terraform/](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/infra/terraform)
- Чистый plan после apply: `terraform validate` Success, `fmt` ok, `terraform plan` → **No changes.**
- Destroy + apply: полный `apply` с пустого аккаунта выполнен 2026-12-12 (история PR #3, #8); `destroy` выполняется после записи видео (раздел 15)
- State: локальный, в .gitignore (`*.tfstate`)
- Особенность Learner Lab: бакет для бэкапов создаётся через `terraform_data` + AWS CLI, потому что SCP запрещает чтение настроек object-lock ([ADR 0004](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/docs/adr/0004-backup-strategy.md))

## 14. Решения (ADR)

| # | Решение | Рассмотренные альтернативы | Почему |
|---|---|---|---|
| 0001 | k3s на 2 EC2 | EKS, kind/k3d | Learner Lab не позволяет создать роли для EKS; стоимость |
| 0002 | Loki + Alloy, хранение 7 дней | Fluent Bit → CloudWatch | вариант; один интерфейс с Grafana |
| 0003 | Secrets Manager + скрипт синхронизации | ESO, sealed secrets | нет IRSA в Learner Lab; просто |
| 0004 | ночной mysqldump в S3, lifecycle 30 дней | снапшоты EBS, binlog PITR | переносимо, простой restore |

## 15. Стоимость и удаление
- Оценка: [docs/cost.md](https://github.com/Baysuultan/dv-suanbai-baisultan-0172-campus-platform/blob/main/docs/cost.md) (~$108 в месяц, если оставить работать; ~$3,6 за один день)
- Удаление: `terraform destroy` выполняется сразу после финального тега; вывод сохраняется в `evidence/terraform-destroy.txt`

## 16. Выводы
- Самое сложное: ограничения Learner Lab (нет IAM-ролей, SCP запрещает чтение object-lock в S3, учётные данные истекают) и init-скрипт MySQL, который незаметно ломал entrypoint. Решено через дизайн только на instance profile, бакет, созданный через CLI, и чтение логов первого запуска контейнера (`kubectl logs --previous`).
- Что сделал бы при большем времени: External Secrets Operator, HTTPS через cert-manager, удалённый state Terraform в S3, PR, распределённые на несколько дней.
