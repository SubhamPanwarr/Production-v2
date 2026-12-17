locals {
  rds_alarm_definitions = {
    high-cpu = {
      metric     = "CPUUtilization"
      threshold  = 80
      statistic  = "Average"
      comparison = "GreaterThanOrEqualToThreshold"
    }

    low-storage = {
      metric     = "FreeStorageSpace"
      threshold  = 5368709120
      statistic  = "Minimum"
      comparison = "LessThanOrEqualToThreshold"
    }

    low-memory = {
      metric     = "FreeableMemory"
      threshold  = 134217728
      statistic  = "Minimum"
      comparison = "LessThanOrEqualToThreshold"
    }

    high-connections = {
      metric     = "DatabaseConnections"
      threshold  = 50
      statistic  = "Maximum"
      comparison = "GreaterThanOrEqualToThreshold"
    }
  }

  rds_alarms = merge([
    for db_name, db_identifier in var.rds_instances : {
      for alarm_name, config in local.rds_alarm_definitions :
      "${db_name}-${alarm_name}" => merge(config, {
        db_identifier = db_identifier
      })
    }
  ]...)
}

resource "aws_cloudwatch_metric_alarm" "rds" {
  for_each = local.rds_alarms

  alarm_name        = "${var.environment}-${each.key}"
  alarm_description = "RDS monitoring alarm: ${each.key}"

  namespace   = "AWS/RDS"
  metric_name = each.value.metric
  statistic   = each.value.statistic

  period              = 300
  evaluation_periods  = 3
  datapoints_to_alarm = 3

  threshold           = each.value.threshold
  comparison_operator = each.value.comparison

  dimensions = {
    DBInstanceIdentifier = each.value.db_identifier
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]

  treat_missing_data = "missing"

  tags = var.tags
}
