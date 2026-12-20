variable "aws_region" {
  type    = string
  default = "ap-south-1"
}

variable "environment" {
  type    = string
  default = "prod"
}

variable "state_bucket" {
  description = "S3 bucket containing Terraform remote state"
  type        = string
}

variable "infra_state_key" {
  description = "Key for the infrastructure Terraform state"
  type        = string
  default     = "production-v2-india/infra/terraform.tfstate"
}

variable "app_namespace" {
  type    = string
  default = "production"
}

variable "app_service_account_name" {
  type    = string
  default = "production-app"
}

variable "container_log_retention_days" {
  description = "Retention for Container Insights log groups; keep short for the learning environment."
  type        = number
  default     = 7

  validation {
    condition     = contains([1, 3, 5, 7, 14, 30, 60, 90], var.container_log_retention_days)
    error_message = "Choose a supported CloudWatch Logs retention period."
  }
}

variable "cloudwatch_observability_addon_version" {
  description = "Optional exact EKS add-on version. Null selects the AWS default compatible version."
  type        = string
  default     = null
}
