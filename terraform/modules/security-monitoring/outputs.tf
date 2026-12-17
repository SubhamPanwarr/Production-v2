output "rule_names" {
  description = "Security EventBridge rule names"

  value = {
    for name, rule in aws_cloudwatch_event_rule.security :
    name => rule.name
  }
}

output "rule_arns" {
  description = "Security EventBridge rule ARNs"

  value = {
    for name, rule in aws_cloudwatch_event_rule.security :
    name => rule.arn
  }
}
