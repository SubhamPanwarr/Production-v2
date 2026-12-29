locals {
  github_actions_bastion_arn = "arn:aws:ec2:${var.aws_region}:${data.aws_caller_identity.github_actions.account_id}:instance/${module.bastion.instance_id}"

  github_actions_ssm_document_arn = "arn:aws:ssm:${var.aws_region}:${data.aws_caller_identity.github_actions.account_id}:document/prod-eks-deploy-port-forward"
}

resource "aws_iam_role_policy" "github_actions_ssm_tunnel" {
  count = var.enable_github_actions ? 1 : 0

  name = "restricted-eks-ssm-tunnel"
  role = aws_iam_role.github_actions["deploy"].name

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Sid    = "StartRestrictedEKSSession"
        Effect = "Allow"
        Action = "ssm:StartSession"

        Resource = [
          local.github_actions_bastion_arn,
          local.github_actions_ssm_document_arn
        ]

        Condition = {
          BoolIfExists = {
            "ssm:SessionDocumentAccessCheck" = "true"
          }
        }
      },
      {
        Sid    = "DenyOtherSessionTargetsAndDocuments"
        Effect = "Deny"
        Action = "ssm:StartSession"

        NotResource = [
          local.github_actions_bastion_arn,
          local.github_actions_ssm_document_arn
        ]
      },
      {
        Sid    = "ReadApprovedSessionDocument"
        Effect = "Allow"
        Action = "ssm:GetDocument"

        Resource = local.github_actions_ssm_document_arn
      },
      {
        Sid    = "ManageOwnTunnelSession"
        Effect = "Allow"

        Action = [
          "ssmmessages:OpenDataChannel",
          "ssm:TerminateSession"
        ]

        Resource = "arn:aws:ssm:${var.aws_region}:${data.aws_caller_identity.github_actions.account_id}:session/*"

        Condition = {
          StringEquals = {
            "ssm:resourceTag/aws:ssmmessages:session-id" = "$${aws:userid}"
            "ssm:resourceTag/aws:ssmmessages:target-id"  = module.bastion.instance_id
          }
        }
      }
    ]
  })

  depends_on = [
    aws_ssm_document.github_actions_eks_tunnel
  ]
}
