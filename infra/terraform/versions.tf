terraform {
  required_version = ">= 1.6"
  required_providers {
    aws    = { source = "hashicorp/aws", version = "~> 5.80" }
    random = { source = "hashicorp/random", version = "~> 3.6" }
  }
  # State stays local (gitignored). Learner Lab sessions rotate credentials,
  # so a remote backend is optional: see README "Terraform".
}

provider "aws" {
  region = var.region
  default_tags {
    tags = {
      Project = var.prefix
      Owner   = "suanbai-baisultan"
      Theme   = "hostel-guests"
    }
  }
}
