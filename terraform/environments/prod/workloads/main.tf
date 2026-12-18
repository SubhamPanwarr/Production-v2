data "aws_caller_identity" "current" {}

locals {
  cluster_name       = var.eks_cluster_name
  k8s_root           = "${path.module}/../../../../kubernetes/prod"
  ecr_repository_url = "${data.aws_caller_identity.current.account_id}.dkr.ecr.${var.aws_region}.amazonaws.com/${var.ecr_repository_name}"

  template_values = {
    ECR_REPOSITORY_URL = local.ecr_repository_url
    IMAGE_TAG          = var.image_tag
    ALB_ADMIN_CIDR     = var.alb_admin_cidr
  }
}

data "aws_eks_cluster" "this" {
  name = local.cluster_name
}

resource "kubernetes_manifest" "application" {
  for_each = fileset("${local.k8s_root}/03-application", "*.yaml")

  manifest = yamldecode(templatefile("${local.k8s_root}/03-application/${each.value}", local.template_values))

}

resource "kubernetes_manifest" "stateful" {
  for_each = fileset("${local.k8s_root}/04-stateful", "*.yaml")

  manifest = yamldecode(templatefile("${local.k8s_root}/04-stateful/${each.value}", local.template_values))

}

resource "kubernetes_manifest" "operations" {
  for_each = fileset("${local.k8s_root}/05-operations", "*.yaml")

  manifest = yamldecode(templatefile("${local.k8s_root}/05-operations/${each.value}", local.template_values))

  depends_on = [kubernetes_manifest.application, kubernetes_manifest.stateful]
}
