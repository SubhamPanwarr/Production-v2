resource "aws_cloudwatch_metric_alarm" "ebs_stalled_io" {
  for_each = var.ebs_volumes

  alarm_name        = "${var.environment}-${each.key}-stalled-io"
  alarm_description = "EBS stalled I/O detected on ${each.key}"

  namespace   = "AWS/EBS"
  metric_name = "VolumeStalledIOCheck"
  statistic   = "Maximum"

  period              = 60
  evaluation_periods  = 2
  datapoints_to_alarm = 2

  threshold           = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"

  dimensions = {
    VolumeId   = each.value
    InstanceId = var.ebs_volume_instance_ids[each.key]
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]

  treat_missing_data = "missing"

  tags = var.tags
}
