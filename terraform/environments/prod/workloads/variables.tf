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
