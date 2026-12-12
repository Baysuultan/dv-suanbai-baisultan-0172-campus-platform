resource "aws_ecr_repository" "app" {
  name                 = "${var.prefix}-hostel-guests"
  image_tag_mutability = "IMMUTABLE" # SHA and semver tags never move; no "latest"
  force_delete         = true
  image_scanning_configuration {
    scan_on_push = true
  }
  encryption_configuration {
    encryption_type = "KMS"
  }
}

resource "aws_ecr_lifecycle_policy" "app" {
  repository = aws_ecr_repository.app.name
  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep the last 30 images"
      selection    = { tagStatus = "any", countType = "imageCountMoreThan", countNumber = 30 }
      action       = { type = "expire" }
    }]
  })
}

data "aws_caller_identity" "current" {}

locals {
  backup_bucket = "${var.prefix}-backups-${data.aws_caller_identity.current.account_id}"
}

# The bucket itself is created by the AWS CLI from Terraform: the aws provider's
# aws_s3_bucket reads the object-lock configuration on every refresh, and the
# Learner Lab SCP explicitly denies s3:GetBucketObjectLockConfiguration (see ADR 0004).
# Everything else about the bucket (public access block, encryption, lifecycle) is
# normal Terraform resources below.
resource "terraform_data" "backups_bucket" {
  input = {
    bucket = local.backup_bucket
    region = var.region
  }
  provisioner "local-exec" {
    interpreter = ["bash", "-c"]
    command     = "aws s3api head-bucket --bucket ${self.input.bucket} >/dev/null 2>&1 || aws s3api create-bucket --bucket ${self.input.bucket} --region ${self.input.region}"
  }
  provisioner "local-exec" {
    when        = destroy
    interpreter = ["bash", "-c"]
    command     = "aws s3 rb s3://${self.input.bucket} --force"
  }
}

resource "aws_s3_bucket_public_access_block" "backups" {
  bucket                  = terraform_data.backups_bucket.output.bucket
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "backups" {
  bucket = terraform_data.backups_bucket.output.bucket
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Variant backup_retention_days = 30
resource "aws_s3_bucket_lifecycle_configuration" "backups" {
  bucket = terraform_data.backups_bucket.output.bucket
  rule {
    id     = "expire-backups-after-${var.backup_retention_days}-days"
    status = "Enabled"
    filter {
      prefix = "mysql/"
    }
    expiration {
      days = var.backup_retention_days
    }
  }
}
