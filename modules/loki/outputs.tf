output "loki_url" {
  description = "Loki through the gateway NodePort"
  value       = "http://${var.external_hostname}:${var.nodeport}"
}

output "loki_internal_url" {
  description = "In-cluster Loki URL used by the Grafana data source"
  value       = "http://${helm_release.loki.name}:3100"
}
