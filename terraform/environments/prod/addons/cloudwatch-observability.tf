# Use the existing EKS OIDC provider. The CloudWatch agent, not application
# service accounts or every node, receives the AWS managed publishing policy.
data "aws_iam_policy_document" "cloudwatch_agent_assume_role" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    effect  = "Allow"

    principals {
      type        = "Federated"
      identifiers = [local.oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "${local.eks_oidc_provider}:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "${local.eks_oidc_provider}:sub"
      values   = ["system:serviceaccount:amazon-cloudwatch:cloudwatch-agent"]
    }
  }
}

resource "aws_iam_role" "cloudwatch_agent" {
  name               = "${local.cluster_name}-cloudwatch-agent"
  assume_role_policy = data.aws_iam_policy_document.cloudwatch_agent_assume_role.json
  tags               = local.common_tags
}

resource "aws_iam_role_policy_attachment" "cloudwatch_agent" {
  role       = aws_iam_role.cloudwatch_agent.name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
}

data "aws_eks_addon_version" "cloudwatch_observability" {
  addon_name         = "amazon-cloudwatch-observability"
  kubernetes_version = data.aws_eks_cluster.this.version
  most_recent        = false
}

resource "aws_cloudwatch_log_group" "container_insights" {
  for_each = toset(["application", "dataplane", "host", "performance"])

  name              = "/aws/containerinsights/${local.cluster_name}/${each.key}"
  retention_in_days = var.container_log_retention_days
  tags              = local.common_tags
}

resource "aws_eks_addon" "cloudwatch_observability" {
  cluster_name             = local.cluster_name
  addon_name               = "amazon-cloudwatch-observability"
  addon_version            = coalesce(var.cloudwatch_observability_addon_version, data.aws_eks_addon_version.cloudwatch_observability.version)
  service_account_role_arn = aws_iam_role.cloudwatch_agent.arn

  resolve_conflicts_on_create = "NONE"
  resolve_conflicts_on_update = "PRESERVE"

  # Enhanced (classic) Container Insights and Fluent Bit. NGINX is not an
  # auto-instrumented application, so Application Signals is not needed.
  configuration_values = jsonencode({
    containerInsights  = { enabled = true }
    containerLogs      = { enabled = true }
    applicationSignals = { enabled = false }
    tolerations        = [{ operator = "Exists" }]
  })

  tags = local.common_tags

  depends_on = [
    aws_iam_role_policy_attachment.cloudwatch_agent,
    aws_cloudwatch_log_group.container_insights
  ]
}

output "cloudwatch_observability_addon_version" {
  value = aws_eks_addon.cloudwatch_observability.addon_version
}

output "container_insights_log_groups" {
  value = { for key, group in aws_cloudwatch_log_group.container_insights : key => group.name }
}
