module "cloudwatch" {
  source = "../../../modules/cloudwatch"

  environment    = var.environment
  alert_email    = var.cloudwatch_alert_email
  aws_region     = var.aws_region
  dashboard_name = "${var.environment}-mumbai-infrastructure"

  ec2_instances = {
    bastion = module.bastion.instance_id
    ec2-a   = module.ec2_a.instance_id
  }

  ec2_cpu_threshold = 80

  agent_instances = {
    bastion = module.bastion.instance_id
    ec2-a   = module.ec2_a.instance_id
  }

  ec2_memory_threshold = 80
  ec2_disk_threshold   = 80

  rds_instances = {
    mysql = module.rds.db_instance_identifier
  }

  nat_gateways = {
    nat-vpc-a = aws_nat_gateway.vpc_a.id
  }

  ebs_volumes = {
    bastion-root = module.bastion.root_volume_id
    ec2-a-root   = module.ec2_a.root_volume_id
  }

  ebs_volume_instance_ids = {
    bastion-root = module.bastion.instance_id
    ec2-a-root   = module.ec2_a.instance_id
  }

  s3_buckets = {
    app-data = module.s3.bucket_name
  }

  tags = local.common_tags
}
