variable "trail_name" {
  description = "CloudTrail trail name"
  type        = string
}

variable "bucket_name" {
  description = "Dedicated S3 bucket for CloudTrail logs"
  type        = string
}

variable "retention_days" {
  description = "Audit log retention in days"
  type        = number
  default     = 30
}

variable "force_destroy" {
  description = "Allow deletion of a non-empty audit bucket"
  type        = bool
  default     = false
}

variable "tags" {
  type    = map(string)
  default = {}
}
