variable "raspberry_pi_hostname" {
  description = "Hostname or IP address of the Raspberry Pi"
  type        = string
  default     = "raspberrypi-5"
}

variable "raspberry_pi_user" {
  description = "SSH username for Raspberry Pi connection"
  type        = string
  default     = "rainforest"
}

variable "raspberry_pi_port" {
  description = "SSH port for Raspberry Pi connection"
  type        = number
  default     = 22
}

variable "raspberry_pi_ip" {
  description = "IP address of the Raspberry Pi (used for container-to-host communication)"
  type        = string
  # The Pi is at .128; it briefly held .134 (a DHCP-lease drift, since corrected).
  # terraform.tfvars overrides this, but a fresh clone would otherwise deploy against
  # a host that no longer exists.
  # No default: real value lives in terraform.tfvars (gitignored) so this
  # public repo does not disclose the internal network. 
}

variable "raspberry_pi_host" {
  description = "Complete SSH connection string for Raspberry Pi"
  type        = string
  default     = "" # Will be computed from hostname, user, and port
}

variable "timezone" {
  description = "Timezone for containers"
  type        = string
  default     = "Asia/Taipei"
}

variable "homeassistant_memory" {
  description = "Memory limit for HomeAssistant container (MB)"
  type        = number
  default     = 1024
}

variable "enable_usb_devices" {
  description = "Enable USB device access for HomeAssistant (Zigbee/Z-Wave)"
  type        = bool
  default     = false
}

variable "pihole_web_port" {
  description = "External port for Pi-hole web interface"
  type        = number
  default     = 8080
}

variable "homepage_port" {
  description = "External port for Homepage dashboard"
  type        = number
  default     = 80
}

variable "openspeedtest_ports" {
  description = "External ports for OpenSpeedTest"
  type = object({
    http  = number
    https = number
  })
  default = {
    http  = 3000
    https = 3001
  }
}

variable "enable_open_design" {
  description = "Deploy OpenDesign (design-agent workspace) on the Pi; LAN-only, reachable from the Mac Mini"
  type        = bool
  default     = false
}

variable "open_design_api_token" {
  description = "OpenDesign OD_API_TOKEN (openssl rand -hex 32); required when enable_open_design is true"
  type        = string
  sensitive   = true
  default     = ""
}

variable "open_design_memory" {
  description = "Memory limit for the OpenDesign container (MB)"
  type        = number
  default     = 384
}

variable "music_assistant_memory" {
  description = "Memory limit for Music Assistant container (MB)"
  type        = number
  default     = 512
}

variable "homebridge_web_port" {
  description = "External port for Homebridge web interface"
  type        = number
  default     = 8581
}

variable "homebridge_memory" {
  description = "Memory limit for Homebridge container (MB)"
  type        = number
  default     = 512
}


variable "log_max_size" {
  description = "Maximum log file size"
  type        = string
  default     = "50m"
}

variable "log_max_files" {
  description = "Maximum number of log files to keep"
  type        = number
  default     = 3
}

# Kubernetes Cluster Configuration
variable "enable_k8s_cluster" {
  description = "Enable K3s cluster on Pi 5"
  type        = bool
  default     = true
}

variable "k8s_cluster_name" {
  description = "Name of the K3s cluster"
  type        = string
  default     = "rpi5-homelab"
}

# Observability Stack Configuration
variable "enable_prometheus" {
  description = "Enable Prometheus monitoring"
  type        = bool
  default     = true
}

variable "enable_loki" {
  description = "Enable Loki logging stack"
  type        = bool
  default     = true
}

variable "enable_tempo" {
  description = "Enable Tempo distributed tracing"
  type        = bool
  default     = false
}

variable "enable_mimir" {
  description = "Enable Mimir long-term metrics storage"
  type        = bool
  default     = false
}

# This variable is redefined below with detailed component settings

variable "grafana_admin_password" {
  description = "Admin password for Grafana (set in terraform.tfvars — no default to prevent accidental use of a weak password)"
  type        = string
  sensitive   = true
}

variable "homeassistant_token" {
  description = "Home Assistant long-lived access token for Prometheus scraping via /api/prometheus"
  type        = string
  sensitive   = true
  default     = ""
}

# Additional K8s configuration variables (added to existing K8s section above)
variable "k8s_enable_monitoring" {
  description = "Enable monitoring namespace and features"
  type        = bool
  default     = true
}

variable "k8s_enable_ingress" {
  description = "Enable ingress namespace and features"
  type        = bool
  default     = true
}

variable "k8s_enable_resource_quotas" {
  description = "Enable resource quotas for namespaces"
  type        = bool
  default     = true
}

variable "k8s_enable_network_policies" {
  description = "Enable network policies for security"
  type        = bool
  default     = true
}

variable "k8s_monitoring_namespace" {
  description = "Kubernetes monitoring namespace"
  type        = string
  default     = "monitoring"
}

variable "k8s_storage_class" {
  description = "Default storage class for K8s"
  type        = string
  default     = "local-path"
}

# Kubernetes connection settings
variable "k8s_config_path" {
  description = "Path to kubeconfig file"
  type        = string
  default     = "~/.kube/config"
}

variable "k8s_config_context" {
  description = "Kubernetes context to use"
  type        = string
  default     = ""
}

variable "k8s_insecure_skip_tls_verify" {
  description = "Skip TLS verification for K8s API"
  type        = bool
  default     = false
}

# Kubernetes API hostname used for provider connection (must match API server certificate SANs)
variable "k8s_api_hostname" {
  description = "Hostname or IP for Kubernetes API server (SNI must match certificate)"
  type        = string
  default     = "raspberrypi-5"
}

# Monitoring Stack Chart Versions
variable "prometheus_chart_version" {
  description = "Version of kube-prometheus-stack Helm chart"
  type        = string
  # 87.19.0 ships Grafana 13.x (the Grafana image is pinned to 13.1.1 in
  # modules/prometheus-stack — 13.0.0 has a storage-migration bug that can lose
  # dashboards). Upgrading MAJOR versions requires applying the matching
  # prometheus-operator CRDs first; Helm never upgrades CRDs itself:
  #   kubectl apply --server-side --force-conflicts -f \
  #     https://raw.githubusercontent.com/prometheus-operator/prometheus-operator/v0.87.0/example/prometheus-operator-crd/monitoring.coreos.com_<crd>.yaml
  default = "87.19.0"
}

variable "loki_helm_chart_version" {
  # Renamed from loki_chart_version when loki-stack was replaced (2026-12), so an old
  # tfvars entry holding a loki-stack version cannot be fed to the loki chart.
  description = "Version of Grafana's loki Helm chart (monolithic mode)"
  type        = string
  default     = "7.7.0"
}

# Monitoring Service Ports (NodePort)
variable "prometheus_port" {
  description = "NodePort for Prometheus service"
  type        = number
  default     = 30090
}

variable "grafana_port" {
  description = "NodePort for Grafana service"
  type        = number
  default     = 30080
}

variable "alertmanager_port" {
  description = "NodePort for AlertManager service"
  type        = number
  default     = 30093
}

variable "loki_port" {
  description = "NodePort for Loki service"
  type        = number
  default     = 30100
}

# Monitoring Component Toggles
variable "grafana_enabled" {
  description = "Enable Grafana"
  type        = bool
  default     = true
}

variable "alertmanager_enabled" {
  description = "Enable AlertManager"
  type        = bool
  default     = true
}

variable "loki_enabled" {
  description = "Enable Loki logging stack"
  type        = bool
  default     = true
}

variable "tempo_enabled" {
  description = "Enable Tempo for OTLP traces (n8n via Alloy on the Mac)"
  type        = bool
  default     = true
}

variable "smartctl_exporter_enabled" {
  description = "Enable smartctl_exporter for the Pi 5's NVMe SMART health"
  type        = bool
  default     = true
}

# Homepage Configuration Variables
variable "mac_mini_hostname" {
  description = "Mac Mini hostname for service discovery"
  type        = string
  default     = "rainforest-mini.local"
}

variable "homepage_show_docker_stats" {
  description = "Show Docker container statistics in homepage"
  type        = bool
  default     = true
}

variable "homepage_enable_kubernetes_widgets" {
  description = "Enable Kubernetes cluster widgets in homepage"
  type        = bool
  default     = true
}

variable "homepage_title" {
  description = "Homepage dashboard title"
  type        = string
  default     = "Rainforest IoT & Homelab Dashboard"
}

# External Monitoring Targets
variable "mac_mini_ip" {
  description = "Mac mini IP address for monitoring"
  type        = string
  default     = "100.86.67.66"
}


variable "pihole_password" {
  description = "Pi-hole web password for metrics exporter (Pi-hole v6+)"
  type        = string
  default     = ""
  sensitive   = true
}

# Teleport Node Agent Configuration
variable "enable_teleport_node" {
  description = "Deploy a Teleport node agent on the Pi to join the Mac Mini Teleport cluster"
  type        = bool
  default     = false
}

variable "teleport_proxy_address" {
  description = "Public address of the Teleport proxy hosted on Mac Mini (e.g. tp.rainforest.tools:443)"
  type        = string
  default     = ""
}

variable "teleport_proxy_direct_ip" {
  description = "Mac tailnet IP serving the Teleport proxy directly (e.g. 100.86.67.66), published by Pi-hole for tailnet clients. Needs teleport_direct_access in rainforest-homelab first; empty keeps the Cloudflare path. The Pi's own agent uses teleport_node_proxy_ip instead"
  type        = string
  default     = ""
}

variable "teleport_node_proxy_ip" {
  description = "Address the Pi's own Teleport agent dials for the proxy, e.g. the Mac's LAN IP. Kept separate from teleport_proxy_direct_ip because the tailnet ACL gives tag:homelab no outbound access, so the Pi cannot reach the Mac's tailnet IP. Check `curl -k https://<ip>/webapi/ping` from the Pi first: Pi SSH goes only through Teleport. Empty keeps the Cloudflare path; clearing it and re-applying restores it"
  type        = string
  default     = ""
}

variable "teleport_auth_token" {
  description = "Join token from the Teleport auth server (generate with: tctl tokens add --type=node,app)"
  type        = string
  default     = ""
  sensitive   = true
}

# Docker Image Versions
variable "pihole_image_version" {
  description = "Pi-hole Docker image version"
  type        = string
  default     = "2026.10.1"
}

variable "homebridge_image_version" {
  description = "Homebridge Docker image version"
  type        = string
  default     = "2026-05-13"
}

variable "homepage_image_version" {
  description = "Homepage Docker image version"
  type        = string
  default     = "v1.13.1"
}

variable "openspeedtest_image_version" {
  description = "OpenSpeedtest Docker image version"
  type        = string
  default     = "v2.0.6"
}

# Detailed Resource Limits for All Components
variable "monitoring_resource_limits" {
  description = "Detailed resource limits for all monitoring components"
  type = object({
    # Prometheus settings
    prometheus_cpu_request    = string
    prometheus_cpu_limit      = string
    prometheus_memory_request = string
    prometheus_memory_limit   = string
    prometheus_storage_size   = string
    prometheus_retention      = string
    prometheus_retention_size = optional(string, "9GB")

    # Grafana settings
    grafana_cpu_request    = string
    grafana_cpu_limit      = string
    grafana_memory_request = string
    grafana_memory_limit   = string
    grafana_storage_size   = string

    # AlertManager settings
    alertmanager_cpu_request    = string
    alertmanager_cpu_limit      = string
    alertmanager_memory_request = string
    alertmanager_memory_limit   = string
    alertmanager_storage_size   = string

    # Loki settings
    loki_cpu_request    = string
    loki_cpu_limit      = string
    loki_memory_request = string
    loki_memory_limit   = string
    loki_storage_size   = string
    loki_retention      = string

    # Promtail was removed in 2026-12 (Alloy collects Pi logs). These stay
    # optional so an older terraform.tfvars that still sets them keeps working.
    promtail_cpu_request    = optional(string)
    promtail_cpu_limit      = optional(string)
    promtail_memory_request = optional(string)
    promtail_memory_limit   = optional(string)
  })
  default = {
    # Prometheus settings
    prometheus_cpu_request    = "200m"
    prometheus_cpu_limit      = "500m"
    prometheus_memory_request = "256Mi"
    prometheus_memory_limit   = "512Mi"
    prometheus_storage_size   = "10Gi"
    prometheus_retention      = "30d"
    prometheus_retention_size = "9GB"

    # Grafana settings
    grafana_cpu_request    = "100m"
    grafana_cpu_limit      = "1000m"
    grafana_memory_request = "256Mi"
    grafana_memory_limit   = "512Mi"
    grafana_storage_size   = "2Gi"

    # AlertManager settings
    alertmanager_cpu_request    = "50m"
    alertmanager_cpu_limit      = "100m"
    alertmanager_memory_request = "64Mi"
    alertmanager_memory_limit   = "128Mi"
    alertmanager_storage_size   = "1Gi"

    # Loki settings
    loki_cpu_request    = "100m"
    loki_cpu_limit      = "500m"
    loki_memory_request = "256Mi"
    loki_memory_limit   = "768Mi"
    loki_storage_size   = "10Gi"
    loki_retention      = "168h"
  }
}

variable "pihole_exporter_version" {
  description = "pihole-exporter Docker image version"
  type        = string
  default     = "v0.4.0"
}

variable "pi_ssh_private_key" {
  description = "SSH private key content for the Alloy config provisioner (store in terraform.tfvars only)"
  type        = string
  sensitive   = true
  default     = ""
}

variable "crowdsec_version" {
  description = "CrowdSec Agent Docker image tag (a -debian variant: journald acquisition needs journalctl)"
  type        = string
  default     = "v1.8.2-debian"
}

variable "ntopng_image_version" {
  description = "Ntopng Docker image tag; Docker Hub publishes only latest, so it is pinned by digest"
  type        = string
  default     = "latest@sha256:39029eaa9b2d4a024aeda49f1889d822a6c72fcd8c960267181140794c1b9833"
}

variable "ntopng_web_port" {
  description = "Ntopng web UI port"
  type        = number
  default     = 3001
}

variable "enable_ntopng" {
  description = "Deploy ntopng traffic analysis container (amd64 only — disable on ARM/RPi)"
  type        = bool
  default     = false
}

variable "blackbox_http_targets" {
  description = "HTTP/HTTPS endpoints for Blackbox Exporter synthetic monitoring"
  type        = list(string)
  default = [
    # AI & Automation
    "https://n8n.rainforest.tools",
    "https://whisper.rainforest.tools",
    "https://comfyui.rainforest.tools",
    # Media & Reading
    # library.rainforest.tools replaced calibre-web (retired); calibre.* now redirects
    # its pages into the library and only keeps serving feeds, APIs and MCP.
    "https://library.rainforest.tools",
    "https://calibre.rainforest.tools",
    "https://rss.rainforest.tools",
    # NOTE: docker-mcp is intentionally absent — its OAuth Worker serves no root
    # handler, so "/" always 404s. It is probed by the blackbox-mcp job instead,
    # which hits /.well-known/oauth-authorization-server and returns 200.
    # IoT & Home
    "https://homepage.rainforest.tools",
    "https://homeassistant.rainforest.tools",
    "https://music-assistant.rainforest.tools",
    "https://bambii.rainforest.tools",
    "https://gfn.rainforest.tools",
  ]
}

variable "blackbox_mcp_targets" {
  description = "MCP OAuth gateway endpoints — probed via /.well-known/oauth-authorization-server (200 = OAuth layer up, no token needed)"
  type        = list(string)
  default = [
    "https://docker-mcp.rainforest.tools",
    # obsidian.rainforest.tools retired 2026-07-29 — the standalone Obsidian MCP
    # server was folded into the Docker MCP gateway, so probing it only produced a
    # permanently-failing alert.
    "https://calibre-mcp.rainforest.tools",
  ]
}

variable "blackbox_icmp_targets" {
  description = "IP addresses for ICMP ping probes"
  type        = list(string)
  default     = ["192.168.0.1", "1.1.1.1"]
}

# Velero Backup Configuration
variable "velero_chart_version" {
  description = "Velero Helm chart version"
  type        = string
  default     = "12.0.1"
}

# Garage on the Mac Mini replaced MinIO (2026-12). In rainforest-homelab:
#   terraform output -raw garage_access_key ; terraform output -raw garage_secret_key
variable "backup_s3_access_key" {
  description = "Garage key id for Velero and docker-volume-backup (GK...)"
  type        = string
  sensitive   = true
}

variable "backup_s3_secret_key" {
  description = "Garage secret key for Velero and docker-volume-backup"
  type        = string
  sensitive   = true
}

variable "alloy_pi_version" {
  description = "Grafana Alloy version for Pi deployment"
  type        = string
  default     = "v1.21.3"
}

variable "ha_alert_webhook_id" {
  description = "Home Assistant webhook id Alertmanager posts critical alerts to (set in terraform.tfvars only)"
  type        = string
  sensitive   = true
  default     = ""
}

variable "hermes_alert_webhook_secret" {
  description = "Secret of the Hermes `alertmanager` webhook route on the Mac mini (set in terraform.tfvars only); empty keeps alerts phone-only"
  type        = string
  sensitive   = true
  default     = ""
}
