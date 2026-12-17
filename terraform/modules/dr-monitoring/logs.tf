resource "aws_cloudwatch_log_group" "lambda" {
  name              = "/aws/lambda/${var.environment}-dr-backup-monitor"
  retention_in_days = var.log_retention_days

  tags = var.tags
}
