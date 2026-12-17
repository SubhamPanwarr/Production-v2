output "lambda_function_name" {
  value = aws_lambda_function.backup_monitor.function_name
}

output "sns_topic_arn" {
  value = aws_sns_topic.alerts.arn
}

output "log_group_name" {
  value = aws_cloudwatch_log_group.lambda.name
}

output "dashboard_name" {
  value = aws_cloudwatch_dashboard.dr.dashboard_name
}

output "alarm_names" {
  value = {
    backup_health = aws_cloudwatch_metric_alarm.backup_unhealthy.alarm_name
    recovery_age  = aws_cloudwatch_metric_alarm.recovery_point_stale.alarm_name
    lambda_errors = aws_cloudwatch_metric_alarm.lambda_errors.alarm_name
  }
}
