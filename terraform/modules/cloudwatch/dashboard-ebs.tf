locals {
  ebs_dashboard_metrics = [
    {
      metric = "VolumeReadOps"
      title  = "EBS Read Operations"
      stat   = "Sum"
    },
    {
      metric = "VolumeWriteOps"
      title  = "EBS Write Operations"
      stat   = "Sum"
    },
    {
      metric = "VolumeReadBytes"
      title  = "EBS Read Bytes"
      stat   = "Sum"
    },
    {
      metric = "VolumeWriteBytes"
      title  = "EBS Write Bytes"
      stat   = "Sum"
    },
    {
      metric = "VolumeQueueLength"
      title  = "EBS Queue Length"
      stat   = "Average"
    },
    {
      metric = "VolumeStalledIOCheck"
      title  = "EBS Stalled I/O"
      stat   = "Maximum"
    }
  ]

  ebs_dashboard_widgets = [
    for index, config in local.ebs_dashboard_metrics : {
      type   = "metric"
      x      = (index % 2) * 12
      y      = 30 + floor(index / 2) * 6
      width  = 12
      height = 6

      properties = {
        title   = config.title
        region  = var.aws_region
        view    = "timeSeries"
        stacked = false
        stat    = config.stat
        period  = 300

        metrics = [
          [
            {
              expression = "SEARCH('{AWS/EBS,${config.metric == "VolumeStalledIOCheck" ? "VolumeId,InstanceId" : "VolumeId"}} MetricName=\"${config.metric}\"', '${config.stat}', 300)"
              id         = "e1"
            }
          ]
        ]
      }
    }
  ]
}
