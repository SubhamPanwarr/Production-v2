output "app_secrets_role_arn" {
  value = module.eks_secrets_access.role_arn
}

output "alb_controller_role_arn" {
  value = module.alb_controller_iam.iam_role_arn
}

output "cluster_name" {
  value = local.cluster_name
}

output "vpc_id" {
  value = local.vpc_id
}

output "alb_controller_release_name" {
  description = "AWS Load Balancer Controller Helm release"
  value       = helm_release.alb_controller.name
}

output "alb_controller_release_status" {
  description = "AWS Load Balancer Controller Helm release status"
  value       = helm_release.alb_controller.status
}

output "alb_controller_service_account" {
  description = "Service account used by the AWS Load Balancer Controller"
  value       = kubernetes_service_account_v1.alb_controller.metadata[0].name
}

output "cloudwatch_exporter_role_arn" {
  description = "Read-only IRSA role for AWS infrastructure metric collection"
  value       = aws_iam_role.cloudwatch_exporter.arn
}

output "cloudwatch_exporter_release_name" {
  value = helm_release.cloudwatch_exporter.name
}
