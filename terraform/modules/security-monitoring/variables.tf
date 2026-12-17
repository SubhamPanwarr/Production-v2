variable "name" {
  description = "Security monitoring resource name prefix"
  type        = string
}

variable "sns_topic_arn" {
  description = "SNS topic ARN for security notifications"
  type        = string
}

variable "event_patterns" {
  description = "EventBridge event patterns encoded as JSON"
  type        = map(string)
}

variable "tags" {
  type    = map(string)
  default = {}
}
