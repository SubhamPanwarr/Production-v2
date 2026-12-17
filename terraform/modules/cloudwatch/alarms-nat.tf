resource "aws_cloudwatch_metric_alarm" "nat_port_errors" {
  for_each = var.nat_gateways

  alarm_name        = "${var.environment}-${each.key}-port-errors"
  alarm_description = "NAT Gateway port allocation errors"

  namespace   = "AWS/NATGateway"
  metric_name = "ErrorPortAllocation"
  statistic   = "Sum"

  period              = 300
  evaluation_periods  = 1
  datapoints_to_alarm = 1

  threshold           = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"

  dimensions = {
    NatGatewayId = each.value
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]

  treat_missing_data = "missing"

  tags = var.tags
}

resource "aws_cloudwatch_metric_alarm" "nat_packet_drops" {
  for_each = var.nat_gateways

  alarm_name        = "${var.environment}-${each.key}-packet-drops"
  alarm_description = "NAT Gateway excessive packet drops"

  namespace   = "AWS/NATGateway"
  metric_name = "PacketsDropCount"
  statistic   = "Sum"

  period              = 300
  evaluation_periods  = 2
  datapoints_to_alarm = 2

  threshold           = 100
  comparison_operator = "GreaterThanOrEqualToThreshold"

  dimensions = {
    NatGatewayId = each.value
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]

  treat_missing_data = "missing"

  tags = var.tags
}
