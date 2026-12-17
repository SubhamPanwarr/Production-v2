resource "aws_cloudtrail" "audit" {
  name           = var.trail_name
  s3_bucket_name = aws_s3_bucket.audit.id

  enable_logging                = true
  enable_log_file_validation    = true
  include_global_service_events = true
  is_multi_region_trail         = true
  is_organization_trail         = false

  event_selector {
    read_write_type           = "All"
    include_management_events = true
  }

  tags = merge(var.tags, {
    Name    = var.trail_name
    Purpose = "Security-Audit"
  })

  depends_on = [
    aws_s3_bucket_policy.audit,
    aws_s3_bucket_server_side_encryption_configuration.audit,
    aws_s3_bucket_ownership_controls.audit
  ]
}
