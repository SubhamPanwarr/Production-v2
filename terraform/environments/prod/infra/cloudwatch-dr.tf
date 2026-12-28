module "dr_monitoring" {
  count = var.enable_cross_region_backups ? 1 : 0

  source = "../../../modules/dr-monitoring"

  providers = {
    aws = aws.dr
  }

  environment           = var.environment
  dr_region             = var.dr_region
  source_db_resource_id = module.rds.db_resource_id
  replicated_backup_arn = module.rds_dr.automated_backup_replication_id
  alert_email           = var.cloudwatch_alert_email

  recovery_point_threshold_minutes = 60
  log_retention_days               = 7

  tags = merge(local.common_tags, {
    Purpose = "Disaster-Recovery-Monitoring"
  })

  depends_on = [
    module.rds_dr
  ]
}
