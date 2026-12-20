# Single exporter in Mumbai reads CloudWatch metrics in both India regions.
# The kube-prometheus-stack Helm release installs the ServiceMonitor CRD.
resource "helm_release" "cloudwatch_exporter" {
  name       = "aws-cloudwatch-exporter"
  repository = "https://prometheus-community.github.io/helm-charts"
  chart      = "prometheus-yet-another-cloudwatch-exporter"
  version    = "0.52.0"
  namespace  = kubernetes_namespace_v1.monitoring.metadata[0].name

  create_namespace = false
  atomic           = true
  wait             = true
  timeout          = 600

  values = [
    yamlencode({
      fullnameOverride = "aws-cloudwatch-exporter"
      replicaCount     = 1

      serviceAccount = {
        create = true
        name   = "aws-cloudwatch-exporter"
        annotations = {
          "eks.amazonaws.com/role-arn" = aws_iam_role.cloudwatch_exporter.arn
        }
      }

      service = {
        type = "ClusterIP"
        port = 80
      }

      ingress = {
        enabled = false
      }

      # Prevent fallback to the EKS node's IAM credentials.
      extraEnv = [
        { name = "AWS_EC2_METADATA_DISABLED", value = "true" },
        { name = "AWS_STS_REGIONAL_ENDPOINTS", value = "regional" }
      ]

      # Poll CloudWatch in the background once every five minutes.
      extraArgs = {
        "listen-address"               = "0.0.0.0:5000"
        "scraping-interval"            = "300"
        "cloudwatch-concurrency"       = "2"
        "tag-concurrency"              = "2"
        "disable-account-alias-lookup" = "true"
      }

      resources = {
        requests = {
          cpu    = "50m"
          memory = "128Mi"
        }
        limits = {
          cpu    = "250m"
          memory = "256Mi"
        }
      }

      securityContext = {
        allowPrivilegeEscalation = false
        capabilities = {
          drop = ["ALL"]
        }
      }

      config = templatefile("${path.module}/cloudwatch-exporter-config.yaml.tftpl", {
        primary_region = var.aws_region
        dr_region      = var.dr_region
      })

      serviceMonitor = {
        enabled         = true
        namespace       = kubernetes_namespace_v1.monitoring.metadata[0].name
        interval        = "60s"
        timeout         = "30s"
        honorTimestamps = false
        relabelings = [
          {
            action      = "replace"
            targetLabel = "job"
            replacement = "aws-cloudwatch-exporter"
          }
        ]
      }
    })
  ]

  depends_on = [
    aws_iam_role_policy.cloudwatch_exporter,
    helm_release.kube_prometheus_stack
  ]
}
