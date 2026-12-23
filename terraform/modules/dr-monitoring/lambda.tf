data "archive_file" "lambda" {
  type        = "zip"
  source_file = "${path.module}/scripts/backup_health.py"
  output_path = "${path.module}/backup_health.zip"
}

resource "aws_lambda_function" "backup_monitor" {
  function_name = "${var.environment}-dr-backup-monitor"

  role    = aws_iam_role.lambda.arn
  runtime = "python3.12"
  handler = "backup_health.lambda_handler"

  filename         = data.archive_file.lambda.output_path
  source_code_hash = data.archive_file.lambda.output_base64sha256

  memory_size = 128
  timeout     = 30

  environment {
    variables = {
      DR_REGION             = var.dr_region
      SOURCE_DB_RESOURCE_ID = var.source_db_resource_id
      REPLICATED_BACKUP_ARN = var.replicated_backup_arn
    }
  }

  depends_on = [
    aws_iam_role_policy.lambda,
    aws_cloudwatch_log_group.lambda
  ]

  tags = var.tags
}
