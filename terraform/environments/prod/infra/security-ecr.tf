locals {
  ecr_security_events = {
    ecr-high-findings = jsonencode({
      source        = ["aws.ecr"]
      "detail-type" = ["ECR Image Scan"]

      detail = {
        "scan-status" = ["COMPLETE"]

        "repository-name" = [var.ecr_repository_name]

        "finding-severity-counts" = {
          HIGH = [
            {
              numeric = [">", 0]
            }
          ]
        }
      }
    })

    ecr-critical-findings = jsonencode({
      source        = ["aws.ecr"]
      "detail-type" = ["ECR Image Scan"]

      detail = {
        "scan-status" = ["COMPLETE"]

        "repository-name" = [var.ecr_repository_name]

        "finding-severity-counts" = {
          CRITICAL = [
            {
              numeric = [">", 0]
            }
          ]
        }
      }
    })
  }
}
