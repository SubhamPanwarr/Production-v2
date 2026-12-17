variable "name" {
  description = "Name prefix for VPC Flow Logs resources"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID to monitor"
  type        = string
}

variable "traffic_type" {
  description = "Traffic type captured by VPC Flow Logs"
  type        = string
  default     = "REJECT"

  validation {
    condition     = contains(["ACCEPT", "REJECT", "ALL"], var.traffic_type)
    error_message = "Traffic type must be ACCEPT, REJECT or ALL."
  }
}

variable "retention_days" {
  description = "CloudWatch Logs retention period"
  type        = number
  default     = 7
}

variable "aggregation_interval" {
  description = "Maximum flow log aggregation interval in seconds"
  type        = number
  default     = 600

  validation {
    condition     = contains([60, 600], var.aggregation_interval)
    error_message = "Aggregation interval must be 60 or 600 seconds."
  }
}

variable "tags" {
  type    = map(string)
  default = {}
}
