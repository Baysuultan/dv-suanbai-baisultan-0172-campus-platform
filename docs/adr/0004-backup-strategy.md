# 0004. MySQL backups: nightly logical dump to S3 with 30-day lifecycle

- Status: accepted
- Date: 2026-12-12

## Context
Variant: `backup_cron_utc: 36 3 * * *`, `backup_retention_days: 30`. The database is small and
self-hosted in a StatefulSet on one node; losing the node's disk loses the data.

## Decision
- Kubernetes CronJob at `36 3 * * *` (`timeZone: Etc/UTC`): `mysqldump --single-transaction` | gzip in an
  init container, upload with `aws s3 cp` using the node's instance profile (no keys).
- Bucket: KMS-encrypted, public access blocked, lifecycle rule expires `mysql/` objects after **30 days**. Not versioned, so expired dumps are really gone and `terraform destroy` can remove the bucket.
- Learner Lab quirk: its SCP denies `s3:GetBucketObjectLockConfiguration`, which the aws provider reads for every `aws_s3_bucket`. So Terraform creates the bucket through the AWS CLI (`terraform_data` + `local-exec`) and manages its encryption, public access block and lifecycle as normal resources.
- `ops/restore.sh` streams the newest (or a chosen) dump back into MySQL; tested by dropping a table and restoring.

## Consequences
- RPO up to 24 h, RTO minutes. Logical dumps are portable across MySQL versions.
- Alternatives: EBS snapshots (tied to AWS, harder to restore one table), binlog PITR (more moving parts).
