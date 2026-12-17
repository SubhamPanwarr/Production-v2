locals {
  agent_dashboard_metrics = [
    {
      title  = "EC2 Memory Utilization (%)"
      metric = "mem_used_percent"
    },
    {
      title  = "EC2 Root Filesystem Utilization (%)"
      metric = "disk_used_percent"
    }
  ]

  agent_dashboard_widgets = [
    for index, config in local.agent_dashboard_metrics : {
      type   = "metric"
      x      = index * 12
      y      = 48
      width  = 12
      height = 6

      properties = {
        title   = config.title
        region  = var.aws_region
        view    = "timeSeries"
        stacked = false
        stat    = "Average"
        period  = 300

        yAxis = {
          left = {
            min = 0
            max = 100
          }
        }

        metrics = [
          for name, id in var.agent_instances : [
            "CWAgent",
            config.metric,
            "InstanceId",
            id,
            { label = name }
          ]
        ]
      }
    } if length(var.agent_instances) > 0
  ]
}
