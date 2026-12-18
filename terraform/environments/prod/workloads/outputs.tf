output "cluster_name" {
  value = local.cluster_name
}

output "deployed_image" {
  value = "${local.ecr_repository_url}:${var.image_tag}"
}
