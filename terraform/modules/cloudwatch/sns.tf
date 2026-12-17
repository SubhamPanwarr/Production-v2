resource "aws_sns_topic" "alerts" {
  name = "${var.environment}-cloudwatch-alerts"

  tags = merge(var.tags, {
    Name = "${var.environment}-cloudwatch-alerts"
  })
}

resource "aws_sns_topic_subscription" "email" {
  count = var.alert_email != null ? 1 : 0

  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}
