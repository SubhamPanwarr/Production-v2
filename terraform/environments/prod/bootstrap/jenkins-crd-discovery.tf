resource "kubernetes_cluster_role_v1" "jenkins_crd_discovery" {
  metadata {
    name = "jenkins-crd-discovery"
  }

  rule {
    api_groups = ["apiextensions.k8s.io"]
    resources  = ["customresourcedefinitions"]
    verbs      = ["list"]
  }
}

resource "kubernetes_cluster_role_binding_v1" "jenkins_crd_discovery" {
  metadata {
    name = "jenkins-crd-discovery-binding"
  }

  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "ClusterRole"
    name      = kubernetes_cluster_role_v1.jenkins_crd_discovery.metadata[0].name
  }

  subject {
    api_group = "rbac.authorization.k8s.io"
    kind      = "Group"
    name      = "production-jenkins-deployers"
  }
}
