
output "vpc_a_id" {
  value = module.vpc_a.vpc_id
}


output "vpc_a_public_subnet_ids" {
  value = [
    module.vpc_a.public_subnet_id,
    aws_subnet.vpc_a_public_2.id
  ]
}

output "vpc_a_private_subnet_ids" {
  value = [
    module.vpc_a.private_subnet_id,
    aws_subnet.vpc_a_private_2.id
  ]
}

output "bastion_public_ip" {
  value = module.bastion.public_ip
}

output "ec2_a_private_ip" {
  value = module.ec2_a.private_ip
}


output "s3_bucket_name" {
  value = module.s3.bucket_name
}

output "eks_cluster_name" {
  value = module.eks.cluster_name
}

output "eks_cluster_endpoint" {
  value = module.eks.cluster_endpoint
}

output "eks_cluster_certificate_authority_data" {
  value     = module.eks.cluster_certificate_authority_data
  sensitive = true
}

output "eks_oidc_provider_arn" {
  value = module.eks.oidc_provider_arn
}

output "eks_oidc_provider_url" {
  value = module.eks.oidc_provider_url
}

output "eks_node_group_name" {
  value = module.eks.node_group_name
}

output "rds_primary_endpoint" {
  value = module.rds.endpoint
}

output "rds_primary_arn" {
  value = module.rds.db_instance_arn
}

output "rds_secret_arn" {
  value     = module.rds.master_user_secret_arn
  sensitive = true
}

output "rds_cross_region_replica_endpoint" {
  value = module.rds_dr.cross_region_replica_endpoint
}

output "rds_dr_kms_key_arn" {
  value = module.rds_dr.dr_kms_key_arn
}

output "ecr_repository_url" {
  value = module.ecr.repository_url
}

output "dr_vpc_id" {
  description = "Hyderabad DR VPC ID"
  value       = aws_vpc.dr.id
}

output "dr_private_subnet_ids" {
  description = "Hyderabad DR private subnet IDs"
  value = [
    aws_subnet.dr_private_a.id,
    aws_subnet.dr_private_b.id
  ]
}

output "rds_dr_backup_replication_id" {
  description = "Cross-region automated backup replication ID"
  value       = module.rds_dr.automated_backup_replication_id
}

output "cloudwatch_sns_topic_arn" {
  description = "Primary CloudWatch SNS notification topic"
  value       = module.cloudwatch.sns_topic_arn
}

output "cloudwatch_ec2_cpu_alarms" {
  value = module.cloudwatch.ec2_cpu_alarm_names
}

output "cloudwatch_ec2_status_alarms" {
  value = module.cloudwatch.ec2_status_alarm_names
}

output "cloudwatch_rds_alarms" {
  value = module.cloudwatch.rds_alarm_names
}

output "cloudwatch_nat_alarms" {
  value = module.cloudwatch.nat_alarm_names
}

output "eks_cloudwatch_log_group" {
  description = "EKS control plane log group"
  value       = module.eks.cloudwatch_log_group_name
}

output "rds_cloudwatch_log_groups" {
  description = "RDS CloudWatch log groups"
  value       = module.rds.cloudwatch_log_group_names
}

output "cloudwatch_dashboard_name" {
  description = "Mumbai infrastructure monitoring dashboard"
  value       = module.cloudwatch.dashboard_name
}

output "cloudwatch_dashboard_arn" {
  value = module.cloudwatch.dashboard_arn
}

output "cloudwatch_ebs_alarms" {
  description = "EBS monitoring alarm names"
  value       = module.cloudwatch.ebs_alarm_names
}

output "dr_monitoring_lambda_name" {
  value = try(module.dr_monitoring[0].lambda_function_name, null)
}

output "dr_monitoring_sns_topic_arn" {
  value = try(module.dr_monitoring[0].sns_topic_arn, null)
}

output "dr_monitoring_alarm_names" {
  value = try(module.dr_monitoring[0].alarm_names, null)
}

output "dr_monitoring_log_group" {
  value = try(module.dr_monitoring[0].log_group_name, null)
}

output "dr_monitoring_dashboard_name" {
  value = try(module.dr_monitoring[0].dashboard_name, null)
}

output "cloudwatch_ec2_memory_alarms" {
  description = "CloudWatch EC2 memory alarms"
  value       = module.cloudwatch.ec2_memory_alarm_names
}

output "cloudwatch_ec2_disk_alarms" {
  description = "CloudWatch EC2 disk alarms"
  value       = module.cloudwatch.ec2_disk_alarm_names
}

output "vpc_flow_log_id" {
  description = "Mumbai VPC Flow Log ID"
  value       = module.vpc_flow_logs.flow_log_id
}

output "vpc_flow_log_group_name" {
  description = "Mumbai VPC Flow Logs log group"
  value       = module.vpc_flow_logs.log_group_name
}

output "vpc_flow_log_iam_role_arn" {
  description = "IAM role used by Mumbai VPC Flow Logs"
  value       = module.vpc_flow_logs.iam_role_arn
}

output "cloudtrail_name" {
  description = "Multi-region CloudTrail trail name"
  value       = module.cloudtrail.trail_name
}

output "cloudtrail_arn" {
  description = "Multi-region CloudTrail ARN"
  value       = module.cloudtrail.trail_arn
}

output "cloudtrail_audit_bucket_name" {
  description = "Dedicated S3 audit bucket name"
  value       = module.cloudtrail.audit_bucket_name
}

output "cloudtrail_audit_bucket_arn" {
  description = "Dedicated S3 audit bucket ARN"
  value       = module.cloudtrail.audit_bucket_arn
}

output "security_mumbai_rule_names" {
  description = "Mumbai security EventBridge rules"
  value       = module.security_mumbai.rule_names
}

output "security_hyderabad_rule_names" {
  description = "Hyderabad security EventBridge rules"
  value       = try(module.security_hyderabad[0].rule_names, {})
}

output "security_global_rule_names" {
  description = "Global IAM security EventBridge rules"
  value       = module.security_global.rule_names
}

output "global_security_sns_topic_arn" {
  description = "Global IAM security SNS topic ARN"
  value       = aws_sns_topic.global_security.arn
}

output "jenkins_deployer_user_name" {
  description = "Dedicated Jenkins deployment IAM user"
  value       = aws_iam_user.jenkins_deployer.name
}

output "jenkins_deployer_user_arn" {
  description = "Dedicated Jenkins deployment IAM principal ARN"
  value       = aws_iam_user.jenkins_deployer.arn
}
