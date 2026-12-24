variable "environment" {
  description = "Deployment environment"
  type        = string
}

variable "alert_email" {
  description = "Email address for CloudWatch alarm notifications"
  type        = string
  default     = null
}

variable "ec2_instances" {
  description = "Map of EC2 instance names and instance IDs"
  type        = map(string)
  default     = {}
}

variable "ec2_cpu_threshold" {
  description = "EC2 CPU utilization alarm threshold"
  type        = number
  default     = 80
}

variable "tags" {
  description = "Common resource tags"
  type        = map(string)
  default     = {}
}

variable "rds_instances" {
  description = "Map of RDS names and DB instance identifiers"
  type        = map(string)
  default     = {}
}

variable "nat_gateways" {
  description = "Map of NAT Gateway names and IDs"
  type        = map(string)
  default     = {}
}

variable "aws_region" {
  description = "AWS region for dashboard metrics"
  type        = string
}

variable "dashboard_name" {
  description = "CloudWatch dashboard name"
  type        = string
}

variable "s3_buckets" {
  description = "Map of S3 names and bucket names"
  type        = map(string)
  default     = {}
}

variable "ebs_volumes" {
  description = "Map of EBS volume names and volume IDs"
  type        = map(string)
  default     = {}
}

variable "agent_instances" {
  description = "EC2 instances running CloudWatch Agent"
  type        = map(string)
  default     = {}
}

variable "ec2_memory_threshold" {
  description = "EC2 memory utilization alarm threshold"
  type        = number
  default     = 80
}

variable "ec2_disk_threshold" {
  description = "EC2 disk utilization alarm threshold"
  type        = number
  default     = 80
}

variable "ebs_volume_instance_ids" {
  description = "Map of EBS volume names to attached EC2 instance IDs"
  type        = map(string)
  default     = {}
}
