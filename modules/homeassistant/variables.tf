variable "hostname" {
  description = "Hostname of the Raspberry Pi"
  type        = string
  default     = "raspberrypi-5"
}

variable "homeassistant_version" {
  description = "Home Assistant image tag (ghcr.io/home-assistant/home-assistant)"
  type        = string
  default     = "2026.12.2"
}

variable "memory_limit" {
  description = "Memory limit for HomeAssistant container (MB)"
  type        = number
  default     = 1024
}

variable "enable_usb_devices" {
  description = "Enable USB device access for Zigbee/Z-Wave dongles"
  type        = bool
  default     = false
}

variable "timezone" {
  description = "Timezone for the container"
  type        = string
  default     = "Asia/Taipei"
}

variable "ssh_user" {
  description = "SSH user for provisioning HA config on the Pi"
  type        = string
  default     = "rainforest"
}

variable "ssh_port" {
  description = "SSH port on the Pi"
  type        = number
  default     = 22
}

variable "ssh_private_key_path" {
  description = "Path to SSH private key for the Pi (must match authorized_keys on the Pi)"
  type        = string
  default     = "~/.ssh/id_ed25519.rpi5"
}

variable "n8n_webhook_url" {
  description = "n8n HA-event-bridge webhook URL (on the Mac Mini, reached over the LAN). HA POSTs home events here for logging to Obsidian."
  type        = string
}

variable "log_opts" {
  description = "Logging options for the container"
  type        = map(string)
  default = {
    "max-size" = "100m"
    "max-file" = "5"
  }
}

variable "alert_webhook_id" {
  description = "Webhook id the Alertmanager push automation listens on; empty disables the automation"
  type        = string
  sensitive   = true
  default     = ""
}

variable "iphone_entity_prefix" {
  description = "Companion app entity prefix of the phone to chart (e.g. rainforests_iphone for sensor.rainforests_iphone_connection_type). Empty skips the template sensors. The Grafana dashboard in modules/prometheus-stack (uid homelab-iphone) hardcodes rainforests_iphone, so update its JSON too when changing this."
  type        = string
  default     = ""
}

variable "presence_trackers" {
  description = "Companion app phone trackers that count as someone being home (switch.anyone_home in Google Home). Phones only: a tablet left at home would keep it on. Empty skips the Google Home writer."
  type        = list(string)
  default     = []
}
