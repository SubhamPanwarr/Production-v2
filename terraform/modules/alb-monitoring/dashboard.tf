locals {
  additional_dashboard_metrics = {
    requests = {
      metric     = "RequestCount"
      statistic  = "Sum"
      period     = 300
      dimensions = local.alb_dimensions
    }

    active-connections = {
      metric     = "ActiveConnectionCount"
      statistic  = "Sum"
      period     = 60
      dimensions = local.alb_dimensions
    }

    new-connections = {
      metric     = "NewConnectionCount"
      statistic  = "Sum"
      period     = 300
      dimensions = local.alb_dimensions
    }

    processed-bytes = {
      metric     = "ProcessedBytes"
      statistic  = "Sum"
      period     = 300
      dimensions = local.alb_dimensions
    }
  }

  dashboard_metrics = merge(
    local.alarm_definitions,
    local.additional_dashboard_metrics
  )
}

resource "aws_cloudwatch_dashboard" "alb" {
  dashboard_name = "${var.environment}-${var.alb_name}-monitoring"

  dashboard_body = jsonencode({
    start = "-P3D"

    widgets = [
      for index, name in keys(local.dashboard_metrics) : {
        type   = "metric"
        x      = (index % 2) * 12
        y      = floor(index / 2) * 6
        width  = 12
        height = 6

        properties = {
          title   = local.dashboard_metrics[name].metric
          region  = var.aws_region
          view    = "timeSeries"
          stacked = false
          stat    = local.dashboard_metrics[name].statistic
          period  = local.dashboard_metrics[name].period

          metrics = [
            concat(
              [
                "AWS/ApplicationELB",
                local.dashboard_metrics[name].metric
              ],
              flatten([
                for dimension, value in local.dashboard_metrics[name].dimensions :
                [dimension, value]
              ])
            )
          ]
        }
      }
    ]
  })
}
