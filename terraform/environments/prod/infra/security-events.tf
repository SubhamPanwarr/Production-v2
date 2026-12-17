locals {
  regional_security_events = {
    security-groups = jsonencode({
      source        = ["aws.ec2"]
      "detail-type" = ["AWS API Call via CloudTrail"]

      detail = {
        eventSource = ["ec2.amazonaws.com"]

        eventName = [
          "AuthorizeSecurityGroupIngress",
          "AuthorizeSecurityGroupEgress",
          "RevokeSecurityGroupIngress",
          "RevokeSecurityGroupEgress",
          "ModifySecurityGroupRules",
          "DeleteSecurityGroup"
        ]
      }
    })

    s3-security = jsonencode({
      source        = ["aws.s3"]
      "detail-type" = ["AWS API Call via CloudTrail"]

      detail = {
        eventSource = ["s3.amazonaws.com"]

        eventName = [
          "PutBucketPolicy",
          "DeleteBucketPolicy",
          "PutBucketPublicAccessBlock",
          "DeleteBucketPublicAccessBlock",
          "DeleteBucket"
        ]
      }
    })

    kms-security = jsonencode({
      source        = ["aws.kms"]
      "detail-type" = ["AWS API Call via CloudTrail"]

      detail = {
        eventSource = ["kms.amazonaws.com"]

        eventName = [
          "DisableKey",
          "ScheduleKeyDeletion",
          "PutKeyPolicy"
        ]
      }
    })

    secrets-security = jsonencode({
      source        = ["aws.secretsmanager"]
      "detail-type" = ["AWS API Call via CloudTrail"]

      detail = {
        eventSource = ["secretsmanager.amazonaws.com"]

        eventName = [
          "DeleteSecret",
          "PutResourcePolicy",
          "DeleteResourcePolicy",
          "CancelRotateSecret"
        ]
      }
    })

    secrets-rotation = jsonencode({
      source        = ["aws.secretsmanager"]
      "detail-type" = ["AWS Service Event via CloudTrail"]

      detail = {
        eventSource = ["secretsmanager.amazonaws.com"]
        eventName   = ["RotationFailed"]
      }
    })
  }

  cloudtrail_security_events = {
    cloudtrail-security = jsonencode({
      source        = ["aws.cloudtrail"]
      "detail-type" = ["AWS API Call via CloudTrail"]

      detail = {
        eventSource = ["cloudtrail.amazonaws.com"]

        eventName = [
          "StopLogging",
          "DeleteTrail",
          "UpdateTrail",
          "PutEventSelectors"
        ]
      }
    })
  }

  global_security_events = {
    iam-security = jsonencode({
      source        = ["aws.iam"]
      "detail-type" = ["AWS API Call via CloudTrail"]

      detail = {
        eventSource = ["iam.amazonaws.com"]

        eventName = [
          "DeleteRole",
          "AttachRolePolicy",
          "DetachRolePolicy",
          "PutRolePolicy",
          "DeleteRolePolicy",
          "UpdateAssumeRolePolicy",
          "CreatePolicyVersion",
          "SetDefaultPolicyVersion",
          "AttachUserPolicy",
          "PutUserPolicy",
          "CreateAccessKey",
          "DeleteAccessKey"
        ]
      }
    })
  }
}
