module "bastion_cloudwatch_iam" {
  source = "../../../modules/iam-cloudwatch-agent"

  role_name = "prod-bastion-cloudwatch-role"

  tags = local.common_tags
}
