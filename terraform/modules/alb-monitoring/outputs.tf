output "dashboard_name" {
  value = aws_cloudwatch_dashboard.alb.dashboard_name
}

output "dashboard_arn" {
  value = aws_cloudwatch_dashboard.alb.dashboard_arn
}

output "alarm_names" {
  value = {
    for name, alarm in aws_cloudwatch_metric_alarm.alb :
    name => alarm.alarm_name
  }
}
