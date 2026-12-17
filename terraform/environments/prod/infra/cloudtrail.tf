data "aws_caller_identity" "audit_account" {}

module "cloudtrail" {
  source = "../../../modules/cloudtrail"

  trail_name = "${var.environment}-security-audit"

  bucket_name = "prod-v2-audit-${data.aws_caller_identity.audit_account.account_id}-mumbai"

  retention_days = 30
  force_destroy  = true

  tags = local.common_tags
}
