# Mumbai security monitoring
module "security_mumbai" {
  source = "../../../modules/security-monitoring"

  name          = "${var.environment}-mumbai"
  sns_topic_arn = module.cloudwatch.sns_topic_arn

  event_patterns = merge(
    local.regional_security_events,
    local.cloudtrail_security_events,
    local.ecr_security_events
  )

  tags = local.common_tags
}

# Hyderabad DR security monitoring
module "security_hyderabad" {
  count = var.enable_cross_region_backups ? 1 : 0

  source = "../../../modules/security-monitoring"

  providers = {
    aws = aws.dr
  }

  name          = "${var.environment}-hyderabad"
  sns_topic_arn = module.dr_monitoring[0].sns_topic_arn

  event_patterns = local.regional_security_events

  tags = local.common_tags
}

# Global IAM security monitoring
module "security_global" {
  source = "../../../modules/security-monitoring"

  providers = {
    aws = aws.global
  }

  name          = "${var.environment}-global"
  sns_topic_arn = aws_sns_topic.global_security.arn

  event_patterns = local.global_security_events

  tags = local.common_tags
}
