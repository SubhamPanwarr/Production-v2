resource "aws_cloudwatch_event_rule" "security" {
  for_each = var.event_patterns

  name          = "${var.name}-${each.key}"
  description   = "Security monitoring for ${each.key}"
  event_pattern = each.value
  state         = "ENABLED"

  tags = var.tags
}

resource "aws_cloudwatch_event_target" "sns" {
  for_each = var.event_patterns

  rule      = aws_cloudwatch_event_rule.security[each.key].name
  target_id = "SecuritySNS"
  arn       = var.sns_topic_arn

  depends_on = [
    aws_sns_topic_policy.security
  ]
}
