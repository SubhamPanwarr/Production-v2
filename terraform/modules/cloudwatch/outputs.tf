output "sns_topic_arn" {
  description = "SNS topic ARN for monitoring alerts"
  value       = aws_sns_topic.alerts.arn
}

output "ec2_cpu_alarm_names" {
  description = "EC2 CPU alarm names"
  value = {
    for name, alarm in aws_cloudwatch_metric_alarm.ec2_cpu :
    name => alarm.alarm_name
  }
}

output "ec2_status_alarm_names" {
  description = "EC2 status check alarm names"
  value = {
    for name, alarm in aws_cloudwatch_metric_alarm.ec2_status :
    name => alarm.alarm_name
  }
}

output "rds_alarm_names" {
  description = "RDS CloudWatch alarm names"
  value = {
    for name, alarm in aws_cloudwatch_metric_alarm.rds :
    name => alarm.alarm_name
  }
}

output "nat_alarm_names" {
  description = "NAT Gateway CloudWatch alarm names"
  value = {
    port_errors = {
      for name, alarm in aws_cloudwatch_metric_alarm.nat_port_errors :
      name => alarm.alarm_name
    }
    packet_drops = {
      for name, alarm in aws_cloudwatch_metric_alarm.nat_packet_drops :
      name => alarm.alarm_name
    }
  }
}

output "dashboard_name" {
  description = "CloudWatch infrastructure dashboard name"
  value       = aws_cloudwatch_dashboard.infrastructure.dashboard_name
}

output "dashboard_arn" {
  description = "CloudWatch infrastructure dashboard ARN"
  value       = aws_cloudwatch_dashboard.infrastructure.dashboard_arn
}

output "ebs_alarm_names" {
  description = "EBS CloudWatch alarm names"
  value = {
    for name, alarm in aws_cloudwatch_metric_alarm.ebs_stalled_io :
    name => alarm.alarm_name
  }
}

output "ec2_memory_alarm_names" {
  description = "EC2 memory utilization alarm names"
  value = {
    for name, alarm in aws_cloudwatch_metric_alarm.ec2_memory :
    name => alarm.alarm_name
  }
}

output "ec2_disk_alarm_names" {
  description = "EC2 disk utilization alarm names"
  value = {
    for name, alarm in aws_cloudwatch_metric_alarm.ec2_disk :
    name => alarm.alarm_name
  }
}
