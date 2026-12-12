variable "prefix" {
  description = "Variant resource_prefix: start of every resource name"
  type        = string
  default     = "dv-suanbai-baisultan-0172"
}

variable "region" {
  description = "AWS region (Learner Lab only allows us-east-1)"
  type        = string
  default     = "us-east-1"
}

variable "vpc_cidr" {
  description = "Variant vpc_cidr"
  type        = string
  default     = "10.183.0.0/16"
}

variable "public_subnet_cidr" {
  type    = string
  default = "10.183.1.0/24"
}

variable "private_subnet_cidr" {
  type    = string
  default = "10.183.2.0/24"
}

variable "admin_cidr" {
  description = "Your public IP as x.x.x.x/32: the only source allowed to reach the k3s API (6443). No SSH is opened; use SSM."
  type        = string
}

variable "instance_profile_name" {
  description = "Instance profile for the nodes. Learner Lab cannot create IAM roles, so use the provided LabInstanceProfile."
  type        = string
  default     = "LabInstanceProfile"
}

variable "server_instance_type" {
  type    = string
  default = "t3.medium"
}

variable "agent_instance_type" {
  type    = string
  default = "t3.medium"
}

variable "backup_retention_days" {
  description = "Variant backup_retention_days: lifecycle expiry on the backup bucket"
  type        = number
  default     = 30
}

variable "k3s_version" {
  type    = string
  default = "v1.33.5+k3s1"
}
