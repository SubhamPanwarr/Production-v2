variable "aws_region" {
  type    = string
  default = "ap-south-1"
}

variable "eks_cluster_name" {
  type    = string
  default = "production-eks-cluster"
}

variable "ecr_repository_name" {
  type    = string
  default = "production-app"
}

variable "image_tag" {
  description = "Immutable application image tag already pushed to ECR"
  type        = string
}

variable "alb_admin_cidr" {
  description = "Single administrator IPv4 address allowed to access the lab ALB"
  type        = string

  validation {
    condition = (
      can(cidrnetmask(var.alb_admin_cidr)) &&
      endswith(var.alb_admin_cidr, "/32")
    )

    error_message = "ALB administrator CIDR must be a valid IPv4 /32."
  }
}

variable "use_ssm_eks_tunnel" {
  description = "Connect to EKS over the approved local SSM tunnel"
  type        = bool
  default     = false
}
