output "kubeconfig_path" {
  description = "Use with: export KUBECONFIG=$(terraform output -raw kubeconfig_path)"
  value       = kind_cluster.this.kubeconfig_path
}

output "app_url" {
  value = "http://localhost:${var.http_port}"
}
