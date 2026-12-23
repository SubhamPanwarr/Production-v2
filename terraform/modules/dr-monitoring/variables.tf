variable "environment" {
  type = string
}

variable "dr_region" {
  type = string
}

variable "source_db_resource_id" {
  description = "Immutable resource ID of the primary RDS instance"
  type        = string
}

variable "alert_email" {
  type    = string
  default = null
}

variable "recovery_point_threshold_minutes" {
  type    = number
  default = 60
}

variable "log_retention_days" {
  type    = number
  default = 7
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "replicated_backup_arn" {
  description = "ARN of the replicated RDS automated backup in the DR region"
  type        = string
}
