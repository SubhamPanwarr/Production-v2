variable "role_name" {
  description = "IAM role name for CloudWatch Agent"
  type        = string
}

variable "tags" {
  type    = map(string)
  default = {}
}
