locals {
  alb_dimensions = {
    LoadBalancer = var.alb_arn_suffix
  }

  target_dimensions = {
    LoadBalancer = var.alb_arn_suffix
    TargetGroup  = var.target_group_arn_suffix
  }

  alarm_definitions = {
    alb-5xx = {
      metric     = "HTTPCode_ELB_5XX_Count"
      statistic  = "Sum"
      threshold  = 5
      comparison = "GreaterThanOrEqualToThreshold"
      period     = 300
      evaluation = 1
      dimensions = local.alb_dimensions
      missing    = "notBreaching"
    }

    target-5xx = {
      metric     = "HTTPCode_Target_5XX_Count"
      statistic  = "Sum"
      threshold  = 5
      comparison = "GreaterThanOrEqualToThreshold"
      period     = 300
      evaluation = 1
      dimensions = local.target_dimensions
      missing    = "notBreaching"
    }

    high-latency = {
      metric     = "TargetResponseTime"
      statistic  = "Average"
      threshold  = 2
      comparison = "GreaterThanOrEqualToThreshold"
      period     = 300
      evaluation = 3
      dimensions = local.target_dimensions
      missing    = "notBreaching"
    }

    no-healthy-targets = {
      metric     = "HealthyHostCount"
      statistic  = "Minimum"
      threshold  = 1
      comparison = "LessThanThreshold"
      period     = 60
      evaluation = 2
      dimensions = local.target_dimensions
      missing    = "breaching"
    }

    unhealthy-targets = {
      metric     = "UnHealthyHostCount"
      statistic  = "Maximum"
      threshold  = 1
      comparison = "GreaterThanOrEqualToThreshold"
      period     = 60
      evaluation = 2
      dimensions = local.target_dimensions
      missing    = "notBreaching"
    }

    target-connection-errors = {
      metric     = "TargetConnectionErrorCount"
      statistic  = "Sum"
      threshold  = 5
      comparison = "GreaterThanOrEqualToThreshold"
      period     = 300
      evaluation = 1
      dimensions = local.target_dimensions
      missing    = "notBreaching"
    }
  }
}

resource "aws_cloudwatch_metric_alarm" "alb" {
  for_each = local.alarm_definitions

  alarm_name        = "${var.environment}-${var.alb_name}-${each.key}"
  alarm_description = "Monitor ${each.value.metric} for ${var.alb_name}"

  namespace           = "AWS/ApplicationELB"
  metric_name         = each.value.metric
  statistic           = each.value.statistic
  threshold           = each.value.threshold
  comparison_operator = each.value.comparison

  period              = each.value.period
  evaluation_periods  = each.value.evaluation
  datapoints_to_alarm = each.value.evaluation

  dimensions         = each.value.dimensions
  treat_missing_data = each.value.missing

  alarm_actions = [var.sns_topic_arn]
  ok_actions    = [var.sns_topic_arn]

  tags = var.tags
}
