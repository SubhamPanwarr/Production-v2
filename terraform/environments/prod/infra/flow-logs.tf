module "vpc_flow_logs" {
  source = "../../../modules/vpc-flow-logs"

  name                 = "prod-vpc-a"
  vpc_id               = module.vpc_a.vpc_id
  traffic_type         = "REJECT"
  retention_days       = 7
  aggregation_interval = 600

  tags = local.common_tags
}
