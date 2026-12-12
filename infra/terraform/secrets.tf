# Placeholders only. Values are set outside Terraform with ops/secrets-init.sh,
# so no secret value ever lands in git or in Terraform code.
locals {
  secret_names = [
    "mysql-root-password",
    "mysql-admin-password",
    "mysql-app-rw-password",
    "mysql-app-ro-password",
    "app-secret-key",
    "grafana-admin-password",
  ]
}

resource "aws_secretsmanager_secret" "this" {
  for_each                = toset(local.secret_names)
  name                    = "${var.prefix}/${each.key}"
  description             = "hostel-guests platform: ${each.key}"
  recovery_window_in_days = 0 # allows destroy + apply with the same names
}
