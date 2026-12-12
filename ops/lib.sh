# Shared settings for ops scripts (sourced).
PREFIX="dv-suanbai-baisultan-0172"
NS="$PREFIX"
REGION="${AWS_REGION:-us-east-1}"
MYSQL_POD="$PREFIX-mysql-0"
APP_DEPLOY="$PREFIX-app"
die() { echo "error: $*" >&2; exit 1; }
need() { for c in "$@"; do command -v "$c" >/dev/null || die "missing tool: $c"; done; }
secret() { aws secretsmanager get-secret-value --region "$REGION" --secret-id "$PREFIX/$1" --query SecretString --output text; }
