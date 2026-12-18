resource "kubernetes_config_map_v1" "production_app_dashboard" {
  metadata {
    name      = "production-app-dashboard"
    namespace = kubernetes_namespace_v1.monitoring.metadata[0].name

    labels = {
      grafana_dashboard = "1"
    }
  }

  data = {
    "production-app.json" = file("${path.module}/dashboards/production-app.json")
  }

  depends_on = [
    helm_release.kube_prometheus_stack
  ]
}
