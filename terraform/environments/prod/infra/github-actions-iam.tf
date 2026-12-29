# Jenkins remains unchanged during migration. GitHub Actions has separate,
# short-lived AWS roles; no long-lived AWS access keys are created.
variable "enable_github_actions" {
  description = "Create GitHub Actions OIDC roles after configuring protected deployment environments."
  type        = bool
  default     = false
}

variable "github_actions_existing_oidc_provider_arn" {
  description = "Existing GitHub IAM OIDC provider ARN to reuse; null creates a Terraform-owned provider."
  type        = string
  default     = null

  validation {
    condition = (
      var.github_actions_existing_oidc_provider_arn == null ||
      can(regex("^arn:aws:iam::[0-9]{12}:oidc-provider/token[.]actions[.]githubusercontent[.]com$", var.github_actions_existing_oidc_provider_arn))
    )
    error_message = "Use the ARN of the GitHub Actions OIDC provider in this account, or null."
  }
}

variable "github_actions_runner_ipv4_cidrs" {
  description = "Optional approved static deployment-runner egress IPv4 addresses (/32 only)."
  type        = list(string)
  default     = []

  validation {
    condition = alltrue([
      for cidr in var.github_actions_runner_ipv4_cidrs :
      can(cidrnetmask(cidr)) && endswith(cidr, "/32")
    ])
    error_message = "Each runner egress CIDR must be an IPv4 /32. Never open the EKS API to all internet addresses."
  }
}

data "aws_caller_identity" "github_actions" {}

locals {
  # Verified repository metadata: created October 24, 2026 (immutable OIDC
  # subject format), owner ID 51792624 and repository ID 1431975074.
  github_actions_subject_prefix = "repo:SubhamPanwarr@51792624/Production-v2@1431975074"

  github_actions_environments = {
    publish = "production-publish"
    deploy  = "production-deploy"
  }

  github_actions_oidc_provider_arn = var.github_actions_existing_oidc_provider_arn != null ? var.github_actions_existing_oidc_provider_arn : try(aws_iam_openid_connect_provider.github_actions[0].arn, null)

  # Same existing workload backend as Jenkins; do not create a second state.
  github_actions_state_prefix = "production-v2-india"
  github_actions_state_bucket = "arn:aws:s3:::${var.jenkins_state_bucket_name}"
  github_actions_state_key    = "${local.github_actions_state_prefix}/workloads/terraform.tfstate"
}

resource "aws_iam_openid_connect_provider" "github_actions" {
  count = var.enable_github_actions && var.github_actions_existing_oidc_provider_arn == null ? 1 : 0

  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
  tags           = merge(local.common_tags, { Component = "GitHub-Actions" })
}

data "aws_iam_policy_document" "github_actions_trust" {
  for_each = var.enable_github_actions ? local.github_actions_environments : {}

  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [local.github_actions_oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    # An environment subject replaces the branch ref in the token. The
    # matching GitHub Environment MUST restrict deployments to trusted branches.
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["${local.github_actions_subject_prefix}:environment:${each.value}"]
    }
  }
}

resource "aws_iam_role" "github_actions" {
  for_each = var.enable_github_actions ? local.github_actions_environments : {}

  name                 = "production-v2-github-actions-${each.key}"
  assume_role_policy   = data.aws_iam_policy_document.github_actions_trust[each.key].json
  max_session_duration = 3600
  tags                 = merge(local.common_tags, { Component = "GitHub-Actions" })

  lifecycle {
    precondition {
      condition = (
        var.github_actions_existing_oidc_provider_arn == null ||
        var.github_actions_existing_oidc_provider_arn == "arn:aws:iam::${data.aws_caller_identity.github_actions.account_id}:oidc-provider/token.actions.githubusercontent.com"
      )
      error_message = "Existing GitHub OIDC provider must belong to the configured AWS account."
    }
  }
}

data "aws_iam_policy_document" "github_actions_publish" {
  count = var.enable_github_actions ? 1 : 0

  statement {
    sid       = "ECRAuthentication"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    sid = "PublishApplicationImage"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:CompleteLayerUpload",
      "ecr:DescribeImages",
      "ecr:DescribeImageScanFindings",
      "ecr:GetDownloadUrlForLayer",
      "ecr:InitiateLayerUpload",
      "ecr:PutImage",
      "ecr:UploadLayerPart"
    ]
    resources = [module.ecr.repository_arn]
  }
}

resource "aws_iam_role_policy" "github_actions_publish" {
  count = var.enable_github_actions ? 1 : 0

  name   = "publish-production-ecr-image"
  role   = aws_iam_role.github_actions["publish"].name
  policy = data.aws_iam_policy_document.github_actions_publish[0].json
}

data "aws_iam_policy_document" "github_actions_deploy" {
  count = var.enable_github_actions ? 1 : 0

  statement {
    sid       = "VerifyPublishedImage"
    actions   = ["ecr:DescribeImages", "ecr:DescribeImageScanFindings"]
    resources = [module.ecr.repository_arn]
  }

  statement {
    sid       = "DescribeMumbaiCluster"
    actions   = ["eks:DescribeCluster"]
    resources = ["arn:aws:eks:${var.aws_region}:${data.aws_caller_identity.github_actions.account_id}:cluster/${module.eks.cluster_name}"]
  }

  statement {
    sid       = "LocateWorkloadsState"
    actions   = ["s3:GetBucketLocation"]
    resources = [local.github_actions_state_bucket]
  }

  statement {
    sid       = "ListWorkloadsState"
    actions   = ["s3:ListBucket"]
    resources = [local.github_actions_state_bucket]

    condition {
      test     = "StringLike"
      variable = "s3:prefix"
      values   = ["${local.github_actions_state_prefix}/workloads/*", "env:/", "env:/*"]
    }
  }

  statement {
    sid       = "ReadWriteWorkloadsState"
    actions   = ["s3:GetObject", "s3:PutObject"]
    resources = ["${local.github_actions_state_bucket}/${local.github_actions_state_key}"]
  }

  statement {
    sid       = "ManageWorkloadsLock"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${local.github_actions_state_bucket}/${local.github_actions_state_key}.tflock"]
  }
}

resource "aws_iam_role_policy" "github_actions_deploy" {
  count = var.enable_github_actions ? 1 : 0

  name   = "deploy-production-workloads"
  role   = aws_iam_role.github_actions["deploy"].name
  policy = data.aws_iam_policy_document.github_actions_deploy[0].json
}

# The existing group is a deliberately restricted deployment group with a
# historical Jenkins name. It is bound to production-only Role permissions
# and list-only CRD discovery by the existing bootstrap configuration.
resource "aws_eks_access_entry" "github_actions_deployer" {
  count = var.enable_github_actions ? 1 : 0

  cluster_name      = module.eks.cluster_name
  principal_arn     = aws_iam_role.github_actions["deploy"].arn
  type              = "STANDARD"
  kubernetes_groups = ["production-jenkins-deployers"]
  tags              = merge(local.common_tags, { Component = "GitHub-Actions-EKS-Access" })
}

output "github_actions_publish_role_arn" {
  description = "Set this as AWS_PUBLISH_ROLE_ARN in the production-publish environment."
  value       = try(aws_iam_role.github_actions["publish"].arn, null)
}

output "github_actions_deploy_role_arn" {
  description = "Set this as AWS_DEPLOY_ROLE_ARN in the production-deploy environment."
  value       = try(aws_iam_role.github_actions["deploy"].arn, null)
}
