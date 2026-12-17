locals {
  dashboard_metric_groups = [
    {
      title     = "EC2 CPU Utilization"
      namespace = "AWS/EC2"
      metric    = "CPUUtilization"
      dimension = "InstanceId"
      resources = var.ec2_instances
      stat      = "Average"
      period    = 300
    },
    {
      title     = "EC2 Status Check Failures"
      namespace = "AWS/EC2"
      metric    = "StatusCheckFailed"
      dimension = "InstanceId"
      resources = var.ec2_instances
      stat      = "Maximum"
      period    = 60
    },
    {
      title     = "RDS CPU Utilization"
      namespace = "AWS/RDS"
      metric    = "CPUUtilization"
      dimension = "DBInstanceIdentifier"
      resources = var.rds_instances
      stat      = "Average"
      period    = 300
    },
    {
      title     = "RDS Database Connections"
      namespace = "AWS/RDS"
      metric    = "DatabaseConnections"
      dimension = "DBInstanceIdentifier"
      resources = var.rds_instances
      stat      = "Maximum"
      period    = 300
    },
    {
      title     = "RDS Free Storage"
      namespace = "AWS/RDS"
      metric    = "FreeStorageSpace"
      dimension = "DBInstanceIdentifier"
      resources = var.rds_instances
      stat      = "Minimum"
      period    = 300
    },
    {
      title     = "RDS Freeable Memory"
      namespace = "AWS/RDS"
      metric    = "FreeableMemory"
      dimension = "DBInstanceIdentifier"
      resources = var.rds_instances
      stat      = "Minimum"
      period    = 300
    },
    {
      title     = "NAT Gateway Port Errors"
      namespace = "AWS/NATGateway"
      metric    = "ErrorPortAllocation"
      dimension = "NatGatewayId"
      resources = var.nat_gateways
      stat      = "Sum"
      period    = 300
    },
    {
      title     = "NAT Gateway Packet Drops"
      namespace = "AWS/NATGateway"
      metric    = "PacketsDropCount"
      dimension = "NatGatewayId"
      resources = var.nat_gateways
      stat      = "Sum"
      period    = 300
    }
  ]

  dashboard_widgets = [
    for index, config in local.dashboard_metric_groups : {
      type   = "metric"
      x      = (index % 2) * 12
      y      = floor(index / 2) * 6
      width  = 12
      height = 6

      properties = {
        title   = config.title
        region  = var.aws_region
        view    = "timeSeries"
        stacked = false
        stat    = config.stat
        period  = config.period

        metrics = [
          for name, id in config.resources : [
            config.namespace,
            config.metric,
            config.dimension,
            id,
            { label = name }
          ]
        ]
      }
    } if length(config.resources) > 0
  ]

  s3_dashboard_widgets = [
    for index, metric in [
      "BucketSizeBytes",
      "NumberOfObjects"
      ] : {
      type   = "metric"
      x      = index * 12
      y      = 24
      width  = 12
      height = 6

      properties = {
        title  = "S3 ${metric}"
        region = var.aws_region
        view   = "timeSeries"
        stat   = "Average"
        period = 86400

        metrics = [
          for name, bucket in var.s3_buckets : [
            "AWS/S3",
            metric,
            "BucketName",
            bucket,
            "StorageType",
            metric == "BucketSizeBytes" ? "StandardStorage" : "AllStorageTypes",
            { label = name }
          ]
        ]
      }
    } if length(var.s3_buckets) > 0
  ]
}

resource "aws_cloudwatch_dashboard" "infrastructure" {
  dashboard_name = var.dashboard_name

  dashboard_body = jsonencode({
    start = "-P3D"

    widgets = concat(
      local.dashboard_widgets,
      local.s3_dashboard_widgets,
      local.ebs_dashboard_widgets,
      local.agent_dashboard_widgets
    )
  })
}
