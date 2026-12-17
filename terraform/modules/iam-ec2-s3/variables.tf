variable "role_name" {
  type = string
}

variable "bucket_arn" {
  type = string
}

variable "enable_cloudwatch_agent" {
  description = "Enable CloudWatch Agent metric publishing"
  type        = bool
  default     = false
}
