variable "name" {
  type = string
}

variable "ami_id" {
  type = string
}

variable "instance_type" {
  type = string
}

variable "subnet_id" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "key_name" {
  type = string
}

variable "admin_cidr" {
  type = string
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "iam_instance_profile" {
  description = "IAM instance profile for the Bastion"
  type        = string
  default     = null
}

variable "user_data" {
  description = "Startup script for the Bastion"
  type        = string
  default     = null
}
