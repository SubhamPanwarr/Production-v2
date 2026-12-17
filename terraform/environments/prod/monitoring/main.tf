module "alb_monitoring" {
  count = var.enable_alb_monitoring ? 1 : 0

  source = "../../../modules/alb-monitoring"

  environment = var.environment
  aws_region  = var.aws_region
  alb_name    = var.alb_name

  alb_arn_suffix = data.aws_lb.application[0].arn_suffix

  target_group_arn_suffix = data.aws_lb_target_group.application[0].arn_suffix

  sns_topic_arn = data.terraform_remote_state.infra[0].outputs.cloudwatch_sns_topic_arn

  tags = {
    Environment = var.environment
    Project     = "Production-v2"
    ManagedBy   = "Terraform"
    Purpose     = "ALB-Monitoring"
  }
}
