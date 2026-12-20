locals {
  application_metric_namespace = "ProductionV2/${local.cluster_name}/Application"

  # Match the text of NGINX access logs inside the Fluent Bit JSON envelope.
  # Probe and ALB health-check requests are excluded by nginx.conf.
  application_log_metrics = {
    RequestCount = "status=[0-9][0-9][0-9]"
    HTTP4xxCount = "status=4[0-9][0-9]"
    HTTP5xxCount = "status=5[0-9][0-9]"
  }

  eks_alarm_metrics = {
    node-cpu-high = {
      metric     = "node_cpu_utilization"
      threshold  = 80
      comparison = "GreaterThanOrEqualToThreshold"
      statistic  = "Average"
      dimensions = { ClusterName = local.cluster_name }
    }
    node-memory-high = {
      metric     = "node_memory_utilization"
      threshold  = 80
      comparison = "GreaterThanOrEqualToThreshold"
      statistic  = "Average"
      dimensions = { ClusterName = local.cluster_name }
    }
    node-filesystem-high = {
      metric     = "node_filesystem_utilization"
      threshold  = 80
      comparison = "GreaterThanOrEqualToThreshold"
      statistic  = "Average"
      dimensions = { ClusterName = local.cluster_name }
    }
    failed-nodes = {
      metric     = "cluster_failed_node_count"
      threshold  = 1
      comparison = "GreaterThanOrEqualToThreshold"
      statistic  = "Maximum"
      dimensions = { ClusterName = local.cluster_name }
    }
    nginx-pods-low = {
      metric     = "service_number_of_running_pods"
      threshold  = 2
      comparison = "LessThanThreshold"
      statistic  = "Minimum"
      dimensions = {
        ClusterName = local.cluster_name
        Namespace   = var.app_namespace
        Service     = "nginx-service"
      }
    }
  }
}

resource "aws_cloudwatch_log_metric_filter" "nginx_access" {
  for_each = local.application_log_metrics

  name           = "${var.environment}-nginx-${each.key}"
  log_group_name = aws_cloudwatch_log_group.container_insights["application"].name
  pattern        = "{ ($.kubernetes.namespace_name = \"${var.app_namespace}\") && ($.kubernetes.container_name = \"nginx\") && ($.log = %cw_access.*${each.value}%) }"

  metric_transformation {
    name          = each.key
    namespace     = local.application_metric_namespace
    value         = "1"
    default_value = 0
    unit          = "Count"
  }
}

resource "aws_cloudwatch_metric_alarm" "eks_health" {
  for_each = local.eks_alarm_metrics

  alarm_name          = "${var.environment}-eks-${each.key}"
  alarm_description   = "Container Insights health baseline: ${each.key}"
  namespace           = "ContainerInsights"
  metric_name         = each.value.metric
  statistic           = each.value.statistic
  dimensions          = each.value.dimensions
  threshold           = each.value.threshold
  comparison_operator = each.value.comparison
  period              = 300
  evaluation_periods  = 2
  datapoints_to_alarm = 2
  treat_missing_data  = "notBreaching"
  alarm_actions       = [data.terraform_remote_state.infra.outputs.cloudwatch_sns_topic_arn]
  ok_actions          = [data.terraform_remote_state.infra.outputs.cloudwatch_sns_topic_arn]
  tags                = local.common_tags
}

resource "aws_cloudwatch_metric_alarm" "nginx_5xx" {
  alarm_name          = "${var.environment}-nginx-application-5xx"
  alarm_description   = "Five or more NGINX HTTP 5xx responses in five minutes."
  namespace           = local.application_metric_namespace
  metric_name         = "HTTP5xxCount"
  statistic           = "Sum"
  threshold           = 5
  comparison_operator = "GreaterThanOrEqualToThreshold"
  period              = 300
  evaluation_periods  = 1
  treat_missing_data  = "notBreaching"
  alarm_actions       = [data.terraform_remote_state.infra.outputs.cloudwatch_sns_topic_arn]
  ok_actions          = [data.terraform_remote_state.infra.outputs.cloudwatch_sns_topic_arn]
  tags                = local.common_tags

  depends_on = [aws_cloudwatch_log_metric_filter.nginx_access]
}

# The standard dashboard covers cluster, application workload, HTTP results
# and centralized logs; Container Insights provides additional drill-downs.
resource "aws_cloudwatch_dashboard" "eks_application" {
  dashboard_name = "${var.environment}-mumbai-eks-application"
  dashboard_body = jsonencode({
    widgets = [
      {
        type = "metric", x = 0, y = 0, width = 12, height = 6
        properties = {
          title = "EKS node resource utilization (%)", region = var.aws_region, period = 300, stat = "Average"
          metrics = [
            ["ContainerInsights", "node_cpu_utilization", "ClusterName", local.cluster_name],
            ["ContainerInsights", "node_memory_utilization", "ClusterName", local.cluster_name],
            ["ContainerInsights", "node_filesystem_utilization", "ClusterName", local.cluster_name]
          ]
        }
      },
      {
        type = "metric", x = 12, y = 0, width = 12, height = 6
        properties = {
          title = "EKS node health", region = var.aws_region, period = 300, stat = "Maximum"
          metrics = [
            ["ContainerInsights", "cluster_node_count", "ClusterName", local.cluster_name],
            ["ContainerInsights", "cluster_failed_node_count", "ClusterName", local.cluster_name]
          ]
        }
      },
      {
        type = "metric", x = 0, y = 6, width = 12, height = 6
        properties = {
          title = "NGINX running pods", region = var.aws_region, period = 60, stat = "Minimum"
          metrics = [
            ["ContainerInsights", "service_number_of_running_pods", "Service", "nginx-service", "Namespace", var.app_namespace, "ClusterName", local.cluster_name]
          ]
        }
      },
      {
        type = "metric", x = 12, y = 6, width = 12, height = 6
        properties = {
          title = "NGINX CPU and memory utilization (%)", region = var.aws_region, period = 300, stat = "Average"
          metrics = [
            ["ContainerInsights", "pod_cpu_utilization", "Service", "nginx-service", "Namespace", var.app_namespace, "ClusterName", local.cluster_name],
            ["ContainerInsights", "pod_memory_utilization", "Service", "nginx-service", "Namespace", var.app_namespace, "ClusterName", local.cluster_name]
          ]
        }
      },
      {
        type = "metric", x = 0, y = 12, width = 12, height = 6
        properties = {
          title = "NGINX HTTP requests and errors", region = var.aws_region, period = 300, stat = "Sum"
          metrics = [
            [local.application_metric_namespace, "RequestCount"],
            [local.application_metric_namespace, "HTTP4xxCount"],
            [local.application_metric_namespace, "HTTP5xxCount"]
          ]
        }
      },
      {
        type = "log", x = 12, y = 12, width = 12, height = 6
        properties = {
          title  = "NGINX p95 request latency (seconds)"
          region = var.aws_region
          view   = "timeSeries"
          query  = "SOURCE '${aws_cloudwatch_log_group.container_insights["application"].name}' | filter kubernetes.namespace_name = '${var.app_namespace}' and kubernetes.container_name = 'nginx' | parse log /request_time=(?<duration_seconds>[0-9.]+)/ | filter ispresent(duration_seconds) | stats pct(duration_seconds, 95) as p95 by bin(5m)"
        }
      },
      {
        type = "log", x = 0, y = 18, width = 24, height = 6
        properties = {
          title  = "Recent NGINX application logs"
          region = var.aws_region
          view   = "table"
          query  = "SOURCE '${aws_cloudwatch_log_group.container_insights["application"].name}' | fields @timestamp, kubernetes.pod_name, log | filter kubernetes.namespace_name = '${var.app_namespace}' and kubernetes.container_name = 'nginx' | sort @timestamp desc | limit 30"
        }
      }
    ]
  })
}

output "cloudwatch_eks_application_dashboard" {
  value = aws_cloudwatch_dashboard.eks_application.dashboard_name
}

output "cloudwatch_application_metric_namespace" {
  value = local.application_metric_namespace
}
