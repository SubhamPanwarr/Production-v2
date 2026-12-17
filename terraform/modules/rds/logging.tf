resource "aws_cloudwatch_log_group" "rds" {
  for_each = toset(var.enabled_cloudwatch_logs_exports)

  name = "/aws/rds/instance/${var.identifier}/${each.value}"

  retention_in_days = var.cloudwatch_log_retention_days

  tags = merge(var.tags, {
    Name = "${var.identifier}-${each.value}-logs"
  })
}
