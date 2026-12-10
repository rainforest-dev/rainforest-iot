variable "namespace" {
  description = "Kubernetes namespace for the exporter"
  type        = string
  default     = "monitoring"
}

variable "chart_version" {
  description = "Version of the prometheus-community/prometheus-smartctl-exporter Helm chart"
  type        = string
  default     = "0.20.1"
}
