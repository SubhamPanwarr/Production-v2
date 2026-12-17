resource "aws_cloudwatch_metric_alarm" "ec2_memory" {
  for_each = var.agent_instances

  alarm_name        = "${var.environment}-${each.key}-high-memory"
  alarm_description = "High memory utilization or missing agent metrics on ${each.key}"

  namespace   = "CWAgent"
  metric_name = "mem_used_percent"
  statistic   = "Average"

  period              = 300
  evaluation_periods  = 3
  datapoints_to_alarm = 3

  threshold           = var.ec2_memory_threshold
  comparison_operator = "GreaterThanOrEqualToThreshold"

  dimensions = {
    InstanceId = each.value
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]

  treat_missing_data = "breaching"

  tags = var.tags
}

resource "aws_cloudwatch_metric_alarm" "ec2_disk" {
  for_each = var.agent_instances

  alarm_name        = "${var.environment}-${each.key}-high-disk"
  alarm_description = "High root filesystem utilization on ${each.key}"

  namespace   = "CWAgent"
  metric_name = "disk_used_percent"
  statistic   = "Average"

  period              = 300
  evaluation_periods  = 3
  datapoints_to_alarm = 3

  threshold           = var.ec2_disk_threshold
  comparison_operator = "GreaterThanOrEqualToThreshold"

  dimensions = {
    InstanceId = each.value
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]

  treat_missing_data = "missing"

  tags = var.tags
}
