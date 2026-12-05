variable "namespace" {
  description = "Kubernetes namespace for Loki"
  type        = string
  default     = "monitoring"
}

variable "chart_version" {
  description = "Version of Grafana's loki Helm chart (not loki-stack)"
  type        = string
}

variable "storage_class" {
  description = "Storage class for the Loki PVC"
  type        = string
  default     = "local-path"
}

variable "external_hostname" {
  description = "Hostname used in the loki_url output"
  type        = string
  default     = "raspberrypi-5"
}

variable "cpu_request" {
  type    = string
  default = "100m"
}

variable "cpu_limit" {
  type    = string
  default = "500m"
}

variable "memory_request" {
  type    = string
  default = "256Mi"
}

variable "memory_limit" {
  type    = string
  default = "768Mi"
}

variable "gomemlimit" {
  description = "GOMEMLIMIT for Loki; keep it below memory_limit"
  type        = string
  default     = "640MiB"
}

variable "storage_size" {
  type    = string
  default = "10Gi"
}

variable "retention" {
  description = "Log retention period"
  type        = string
  default     = "168h"
}

variable "nodeport" {
  description = "NodePort of the Loki gateway (push and query from outside the cluster)"
  type        = number
  default     = 30100
}
