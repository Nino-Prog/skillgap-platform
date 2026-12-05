variable "cluster_name" {
  description = "Name of the local kind cluster."
  type        = string
  default     = "skillgap"
}

variable "node_image" {
  description = "kindest/node image (pins the Kubernetes version)."
  type        = string
  default     = "kindest/node:v1.37.0"
}

variable "http_port" {
  description = "Host port that reaches the Gateway (Traefik's NodePort 30080 is mapped to it)."
  type        = number
  default     = 8080
}

variable "gateway_api_version" {
  description = "Kubernetes Gateway API release whose standard CRDs are installed."
  type        = string
  default     = "v1.7.0"
}

variable "traefik_chart_version" {
  type    = string
  default = "43.1.0"
}

variable "metrics_server_chart_version" {
  type    = string
  default = "3.14.0"
}
