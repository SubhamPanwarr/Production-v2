resource "aws_cloudwatch_metric_alarm" "backup_unhealthy" {
  alarm_name        = "${var.environment}-dr-backup-unhealthy"
  alarm_description = "DR backup unavailable or monitoring data missing"

  namespace   = "ProductionV2/DR"
  metric_name = "BackupHealthy"
  statistic   = "Minimum"

  period              = 1800
  evaluation_periods  = 2
  datapoints_to_alarm = 2

  threshold           = 1
  comparison_operator = "LessThanThreshold"

  dimensions = {
    SourceDBResourceId = var.source_db_resource_id
  }

  treat_missing_data = "breaching"

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]

  tags = var.tags
}

resource "aws_cloudwatch_metric_alarm" "recovery_point_stale" {
  alarm_name        = "${var.environment}-dr-recovery-point-stale"
  alarm_description = "DR recovery point exceeds configured age"

  namespace   = "ProductionV2/DR"
  metric_name = "RecoveryPointAgeMinutes"
  statistic   = "Maximum"

  period              = 1800
  evaluation_periods  = 1
  datapoints_to_alarm = 1

  threshold           = var.recovery_point_threshold_minutes
  comparison_operator = "GreaterThanThreshold"

  dimensions = {
    SourceDBResourceId = var.source_db_resource_id
  }

  treat_missing_data = "notBreaching"

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]

  tags = var.tags
}

resource "aws_cloudwatch_metric_alarm" "lambda_errors" {
  alarm_name        = "${var.environment}-dr-monitor-lambda-errors"
  alarm_description = "DR monitoring Lambda execution failed"

  namespace   = "AWS/Lambda"
  metric_name = "Errors"
  statistic   = "Sum"

  period              = 300
  evaluation_periods  = 1
  datapoints_to_alarm = 1

  threshold           = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"

  dimensions = {
    FunctionName = aws_lambda_function.backup_monitor.function_name
  }

  treat_missing_data = "notBreaching"

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]

  tags = var.tags
}
