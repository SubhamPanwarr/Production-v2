resource "aws_cloudwatch_metric_alarm" "ec2_cpu" {
  for_each = var.ec2_instances

  alarm_name        = "${var.environment}-${each.key}-high-cpu"
  alarm_description = "High CPU utilization on ${each.key}"

  namespace   = "AWS/EC2"
  metric_name = "CPUUtilization"
  statistic   = "Average"

  period              = 300
  evaluation_periods  = 3
  datapoints_to_alarm = 3

  threshold           = var.ec2_cpu_threshold
  comparison_operator = "GreaterThanOrEqualToThreshold"

  dimensions = {
    InstanceId = each.value
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]

  treat_missing_data = "missing"

  tags = var.tags
}

resource "aws_cloudwatch_metric_alarm" "ec2_status" {
  for_each = var.ec2_instances

  alarm_name        = "${var.environment}-${each.key}-status-check"
  alarm_description = "EC2 status check failure on ${each.key}"

  namespace   = "AWS/EC2"
  metric_name = "StatusCheckFailed"
  statistic   = "Maximum"

  period              = 60
  evaluation_periods  = 2
  datapoints_to_alarm = 2

  threshold           = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"

  dimensions = {
    InstanceId = each.value
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]

  treat_missing_data = "missing"

  tags = var.tags
}
