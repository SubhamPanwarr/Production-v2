resource "aws_iam_role_policy" "cloudwatch_agent" {
  count = var.enable_cloudwatch_agent ? 1 : 0

  name = "${var.role_name}-cloudwatch-agent"
  role = aws_iam_role.this.name

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Effect   = "Allow"
        Action   = "cloudwatch:PutMetricData"
        Resource = "*"

        Condition = {
          StringEquals = {
            "cloudwatch:namespace" = "CWAgent"
          }
        }
      },
      {
        Effect = "Allow"

        Action = [
          "ec2:DescribeTags",
          "ec2:DescribeVolumes"
        ]

        Resource = "*"
      }
    ]
  })
}
