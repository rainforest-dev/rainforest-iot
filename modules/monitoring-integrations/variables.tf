# Variables for Monitoring Integrations Module

variable "namespace" {
  description = "Kubernetes namespace for monitoring resources"
  type        = string
  default     = "monitoring"
}

variable "enable_loki_monitoring" {
  description = "Enable Loki ServiceMonitor for Prometheus scraping"
  type        = bool
  default     = true
}

variable "enable_velero_monitoring" {
  description = "Create a ServiceMonitor for Velero's metrics (feeds the VeleroBackup* alerts)"
  type        = bool
  default     = false
}

variable "velero_namespace" {
  description = "Namespace Velero runs in"
  type        = string
  default     = "velero"
}

variable "enable_external_monitoring" {
  description = "Enable monitoring of external services (Mac Mini, Pi-hole)"
  type        = bool
  default     = true
}

variable "enable_custom_alerts" {
  description = "Enable custom homelab alerting rules"
  type        = bool
  default     = true
}

# External service configuration
variable "mac_mini_ip" {
  description = "Mac Mini IP address for monitoring"
  type        = string
  default     = ""
}


variable "raspberry_pi_hostname" {
  description = "Raspberry Pi hostname"
  type        = string
}

variable "pihole_port" {
  description = "Pi-hole web interface port"
  type        = number
  default     = 8080
}

variable "pihole_password" {
  description = "Pi-hole web password for metrics scraping (Pi-hole v6+)"
  type        = string
  default     = ""
  sensitive   = true
}

variable "ntopng_port" {
  description = "Ntopng web UI port (for health check)"
  type        = number
  default     = 3001
}