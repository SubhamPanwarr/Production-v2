output "instance_profile_name" {
  value = aws_iam_instance_profile.this.name

  depends_on = [
    aws_iam_role_policy.cloudwatch_agent
  ]
}

output "role_name" {
  value = aws_iam_role.this.name
}

output "role_arn" {
  value = aws_iam_role.this.arn
}
