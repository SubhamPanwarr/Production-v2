data "aws_iam_policy_document" "cloudwatch_exporter_trust" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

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
      values   = ["system:serviceaccount:monitoring:aws-cloudwatch-exporter"]
    }
  }
}

resource "aws_iam_role" "cloudwatch_exporter" {
  name               = "${local.cluster_name}-cloudwatch-exporter"
  assume_role_policy = data.aws_iam_policy_document.cloudwatch_exporter_trust.json
  tags               = local.common_tags
}

data "aws_iam_policy_document" "cloudwatch_exporter_read" {
  statement {
    sid    = "ReadRegionalMetrics"
    effect = "Allow"
    actions = [
      "cloudwatch:GetMetricData",
      "cloudwatch:GetMetricStatistics",
      "cloudwatch:ListMetrics",
      "tag:GetResources"
    ]
    # These list/read APIs require wildcard resource scope.
    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = distinct([var.aws_region, var.dr_region])
    }
  }
}

resource "aws_iam_role_policy" "cloudwatch_exporter" {
  name   = "read-regional-cloudwatch-metrics"
  role   = aws_iam_role.cloudwatch_exporter.id
  policy = data.aws_iam_policy_document.cloudwatch_exporter_read.json
}
