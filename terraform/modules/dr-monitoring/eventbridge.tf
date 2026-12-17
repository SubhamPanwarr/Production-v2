resource "aws_cloudwatch_event_rule" "backup_check" {
  name                = "${var.environment}-dr-backup-check"
  description         = "Check DR backup health every 30 minutes"
  schedule_expression = "rate(30 minutes)"

  tags = var.tags
}

resource "aws_lambda_permission" "eventbridge" {
  statement_id  = "AllowEventBridgeInvocation"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.backup_monitor.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.backup_check.arn
}

resource "aws_cloudwatch_event_target" "lambda" {
  rule      = aws_cloudwatch_event_rule.backup_check.name
  target_id = "DRBackupMonitor"
  arn       = aws_lambda_function.backup_monitor.arn

  depends_on = [
    aws_lambda_permission.eventbridge
  ]
}
