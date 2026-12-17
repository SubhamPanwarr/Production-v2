resource "aws_sns_topic" "global_security" {
  provider = aws.global

  name = "${var.environment}-global-security-alerts"

  tags = merge(local.common_tags, {
    Purpose = "Global-IAM-Security"
  })
}

resource "aws_sns_topic_subscription" "global_security_email" {
  provider = aws.global

  count = var.cloudwatch_alert_email != null ? 1 : 0

  topic_arn = aws_sns_topic.global_security.arn
  protocol  = "email"
  endpoint  = var.cloudwatch_alert_email
}
