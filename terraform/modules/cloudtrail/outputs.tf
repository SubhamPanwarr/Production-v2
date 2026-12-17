output "trail_name" {
  description = "CloudTrail trail name"
  value       = aws_cloudtrail.audit.name
}

output "trail_arn" {
  description = "CloudTrail trail ARN"
  value       = aws_cloudtrail.audit.arn
}

output "audit_bucket_name" {
  description = "S3 audit bucket name"
  value       = aws_s3_bucket.audit.id
}

output "audit_bucket_arn" {
  description = "S3 audit bucket ARN"
  value       = aws_s3_bucket.audit.arn
}
