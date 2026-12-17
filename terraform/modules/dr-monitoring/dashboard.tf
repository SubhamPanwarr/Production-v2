locals {
  dr_dashboard_metrics = [
    {
      title     = "DR Backup Health"
      namespace = "ProductionV2/DR"
      metric    = "BackupHealthy"
      dimension = "SourceDBResourceId"
      value     = var.source_db_resource_id
      stat      = "Minimum"
      period    = 1800
    },
    {
      title     = "Recovery Point Age (Minutes)"
      namespace = "ProductionV2/DR"
      metric    = "RecoveryPointAgeMinutes"
      dimension = "SourceDBResourceId"
      value     = var.source_db_resource_id
      stat      = "Maximum"
      period    = 1800
    },
    {
      title     = "Lambda Invocations"
      namespace = "AWS/Lambda"
      metric    = "Invocations"
      dimension = "FunctionName"
      value     = aws_lambda_function.backup_monitor.function_name
      stat      = "Sum"
      period    = 1800
    },
    {
      title     = "Lambda Errors"
      namespace = "AWS/Lambda"
      metric    = "Errors"
      dimension = "FunctionName"
      value     = aws_lambda_function.backup_monitor.function_name
      stat      = "Sum"
      period    = 300
    }
  ]
}

resource "aws_cloudwatch_dashboard" "dr" {
  dashboard_name = "${var.environment}-hyderabad-dr"

  dashboard_body = jsonencode({
    start = "-P3D"

    widgets = [
      for index, config in local.dr_dashboard_metrics : {
        type   = "metric"
        x      = (index % 2) * 12
        y      = floor(index / 2) * 6
        width  = 12
        height = 6

        properties = {
          title   = config.title
          region  = var.dr_region
          view    = "timeSeries"
          stacked = false
          stat    = config.stat
          period  = config.period

          metrics = [
            [
              config.namespace,
              config.metric,
              config.dimension,
              config.value
            ]
          ]
        }
      }
    ]
  })
}
