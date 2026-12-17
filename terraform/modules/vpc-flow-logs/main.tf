resource "aws_cloudwatch_log_group" "flow_logs" {
  name              = "/aws/vpc/${var.name}/flow-logs"
  retention_in_days = var.retention_days

  tags = merge(var.tags, {
    Name = "${var.name}-flow-logs"
  })
}

resource "aws_flow_log" "this" {
  vpc_id = var.vpc_id

  traffic_type             = var.traffic_type
  log_destination_type     = "cloud-watch-logs"
  log_destination          = aws_cloudwatch_log_group.flow_logs.arn
  iam_role_arn             = aws_iam_role.flow_logs.arn
  max_aggregation_interval = var.aggregation_interval

  tags = merge(var.tags, {
    Name = "${var.name}-flow-logs"
  })

  depends_on = [
    aws_iam_role_policy.flow_logs
  ]
}
