variable "jenkins_state_bucket_name" {
  description = "S3 bucket containing production Terraform state"
  type        = string
}

data "aws_caller_identity" "jenkins" {}

locals {
  jenkins_state_bucket_arn = "arn:aws:s3:::${var.jenkins_state_bucket_name}"
  jenkins_state_prefix     = "production-v2-india"
}

resource "aws_iam_user" "jenkins_deployer" {
  name          = "production-v2-jenkins-deployer"
  force_destroy = false

  tags = merge(local.common_tags, {
    Component = "Jenkins"
  })
}

resource "aws_iam_user_policy" "jenkins_deployer" {
  name = "production-v2-jenkins-deployment"
  user = aws_iam_user.jenkins_deployer.name

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Sid      = "ECRAuthentication"
        Effect   = "Allow"
        Action   = "ecr:GetAuthorizationToken"
        Resource = "*"
      },
      {
        Sid    = "ECRRepositoryAccess"
        Effect = "Allow"
        Action = [
          "ecr:BatchCheckLayerAvailability",
          "ecr:BatchGetImage",
          "ecr:GetDownloadUrlForLayer",
          "ecr:InitiateLayerUpload",
          "ecr:UploadLayerPart",
          "ecr:CompleteLayerUpload",
          "ecr:PutImage",
          "ecr:DescribeImages",
          "ecr:DescribeRepositories"
        ]
        Resource = module.ecr.repository_arn
      },
      {
        Sid      = "DescribeEKSCluster"
        Effect   = "Allow"
        Action   = "eks:DescribeCluster"
        Resource = "arn:aws:eks:${var.aws_region}:${data.aws_caller_identity.jenkins.account_id}:cluster/${module.eks.cluster_name}"
      },
      {
        Sid      = "StateBucketLocation"
        Effect   = "Allow"
        Action   = "s3:GetBucketLocation"
        Resource = local.jenkins_state_bucket_arn
      },
      {
        Sid      = "ListTerraformState"
        Effect   = "Allow"
        Action   = "s3:ListBucket"
        Resource = local.jenkins_state_bucket_arn

        Condition = {
          StringLike = {
            "s3:prefix" = [
              "${local.jenkins_state_prefix}/workloads/*",
              "env:/",
              "env:/*"
            ]
          }
        }
      },
      {
        Sid    = "ManageWorkloadsState"
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject"
        ]
        Resource = "${local.jenkins_state_bucket_arn}/${local.jenkins_state_prefix}/workloads/terraform.tfstate"
      },
      {
        Sid    = "ManageWorkloadsStateLock"
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject"
        ]
        Resource = "${local.jenkins_state_bucket_arn}/${local.jenkins_state_prefix}/workloads/terraform.tfstate.tflock"
      }
    ]
  })
}
