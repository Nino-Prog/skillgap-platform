# Local Kubernetes platform for SkillGap: a kind cluster with a Gateway API controller (Traefik) and
# metrics-server (for the HorizontalPodAutoscaler). Application manifests live in ../k8s (Kustomize).

resource "kind_cluster" "this" {
  name            = var.cluster_name
  node_image      = var.node_image
  wait_for_ready  = true
  kubeconfig_path = abspath("${path.module}/kubeconfig")

  kind_config {
    kind        = "Cluster"
    api_version = "kind.x-k8s.io/v1alpha4"

    node {
      role = "control-plane"
      # Traefik's NodePort -> a port on the host, so http://localhost:<http_port> reaches the Gateway.
      extra_port_mappings {
        container_port = 30080
        host_port      = var.http_port
        protocol       = "TCP"
      }
    }
    node {
      role = "worker"
    }
  }
}

provider "helm" {
  kubernetes = {
    config_path = kind_cluster.this.kubeconfig_path
  }
}

# Gateway API CRDs (standard channel) are not bundled with the Traefik chart.
resource "terraform_data" "gateway_api_crds" {
  triggers_replace = [kind_cluster.this.id, var.gateway_api_version]

  provisioner "local-exec" {
    command = "kubectl --kubeconfig ${kind_cluster.this.kubeconfig_path} apply --server-side -f https://github.com/kubernetes-sigs/gateway-api/releases/download/${var.gateway_api_version}/standard-install.yaml"
  }
}

resource "helm_release" "traefik" {
  name             = "traefik"
  namespace        = "traefik"
  create_namespace = true
  repository       = "https://traefik.github.io/charts"
  chart            = "traefik"
  version          = var.traefik_chart_version
  wait             = true
  values           = [file("${path.module}/values/traefik.yaml")]

  depends_on = [terraform_data.gateway_api_crds]
}

resource "helm_release" "metrics_server" {
  name       = "metrics-server"
  namespace  = "kube-system"
  repository = "https://kubernetes-sigs.github.io/metrics-server"
  chart      = "metrics-server"
  version    = var.metrics_server_chart_version
  wait       = true
  # kind's kubelets use self-signed serving certificates.
  values = [yamlencode({ args = ["--kubelet-insecure-tls"] })]
}
