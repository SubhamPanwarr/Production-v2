variable "aws_region" {
  type    = string
  default = "ap-south-1"
}

variable "environment" {
  type    = string
  default = "prod"
}

variable "state_bucket" {
  description = "S3 bucket containing Terraform remote states"
  type        = string
}

variable "infra_state_key" {
  type    = string
  default = "production-v2-india/infra/terraform.tfstate"
}

variable "alb_name" {
  description = "Application Load Balancer created by Kubernetes Ingress"
  type        = string
  default     = "production-app-alb"
}

variable "enable_alb_monitoring" {
  description = "Enable monitoring after the application ALB is available"
  type        = bool
  default     = false
}

variable "target_group_arn" {
  description = "ARN of the application target group created by the ALB controller"
  type        = string
  default     = null
}
