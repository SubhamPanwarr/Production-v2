output "alb_dns_name" {
  value = try(data.aws_lb.application[0].dns_name, null)
}

output "alb_arn" {
  value = try(data.aws_lb.application[0].arn, null)
}

output "target_group_arn" {
  value = try(data.aws_lb_target_group.application[0].arn, null)
}

output "alb_dashboard_name" {
  value = try(module.alb_monitoring[0].dashboard_name, null)
}

output "alb_dashboard_arn" {
  value = try(module.alb_monitoring[0].dashboard_arn, null)
}

output "alb_alarm_names" {
  value = try(module.alb_monitoring[0].alarm_names, null)
}
