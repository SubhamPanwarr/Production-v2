terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }

    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
  }
}

provider "aws" {
  region              = var.aws_region
  allowed_account_ids = ["845315051719"]

  default_tags {
    tags = {
      Environment = var.environment
      Project     = "Production"
      ManagedBy   = "Terraform"
      Owner       = "DevOps"
    }
  }
}

provider "aws" {
  alias               = "dr"
  region              = var.dr_region
  allowed_account_ids = ["845315051719"]

  default_tags {
    tags = {
      Environment = var.environment
      Project     = "Production"
      ManagedBy   = "Terraform"
      Owner       = "DevOps"
    }
  }
}

provider "aws" {
  alias               = "global"
  region              = "us-east-1"
  allowed_account_ids = ["845315051719"]

  default_tags {
    tags = {
      Environment = var.environment
      Project     = "Production"
      ManagedBy   = "Terraform"
      Owner       = "DevOps"
    }
  }
}
