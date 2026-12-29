terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.0"
    }
  }
}

provider "aws" {
  region              = var.aws_region
  allowed_account_ids = ["845315051719"]
}

provider "kubernetes" {
  host                   = var.use_ssm_eks_tunnel ? "https://127.0.0.1:8443" : data.aws_eks_cluster.this.endpoint
  tls_server_name        = var.use_ssm_eks_tunnel ? trimprefix(data.aws_eks_cluster.this.endpoint, "https://") : null
  insecure               = false
  cluster_ca_certificate = base64decode(data.aws_eks_cluster.this.certificate_authority[0].data)

  exec {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "aws"
    args = [
      "eks", "get-token",
      "--cluster-name", local.cluster_name,
      "--region", var.aws_region
    ]
  }
}
