resource "kubernetes_service_account_v1" "alb_controller" {
  metadata {
    name      = "aws-load-balancer-controller"
    namespace = "kube-system"

    annotations = {
      "eks.amazonaws.com/role-arn" = module.alb_controller_iam.iam_role_arn
    }

    labels = {
      "app.kubernetes.io/name" = "aws-load-balancer-controller"
    }
  }

  depends_on = [module.alb_controller_iam]
}

resource "helm_release" "alb_controller" {
  name       = "aws-load-balancer-controller"
  repository = "https://aws.github.io/eks-charts"
  chart      = "aws-load-balancer-controller"
  version    = "3.8.0"
  namespace  = "kube-system"

  wait          = true
  atomic        = true
  timeout       = 600
  recreate_pods = false

  values = [
    yamlencode({
      clusterName  = local.cluster_name
      region       = var.aws_region
      vpcId        = local.vpc_id
      replicaCount = 2
      ingressClass = "alb"

      serviceAccount = {
        create = false
        name   = kubernetes_service_account_v1.alb_controller.metadata[0].name
      }

      enableServiceMutatorWebhook = false

      resources = {
        requests = {
          cpu    = "100m"
          memory = "128Mi"
        }
      }
    })
  ]

  depends_on = [
    module.alb_controller_iam,
    kubernetes_service_account_v1.alb_controller,
    aws_eks_addon.vpc_cni
  ]
}
