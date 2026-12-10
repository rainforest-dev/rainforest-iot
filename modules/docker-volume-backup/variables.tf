variable "image_version" {
  description = "offen/docker-volume-backup image version"
  type        = string
  default     = "v2.43.0"
}

variable "s3_endpoint" {
  description = "Garage S3 endpoint on the Mac Mini as host:port (no scheme). Must be the LAN IP — Tailscale is not available inside the Pi5 Docker network."
  type        = string
  default     = "192.168.0.126:9002"
}

variable "s3_endpoint_proto" {
  description = "Protocol for the S3 endpoint: http or https."
  type        = string
  default     = "http"
}

variable "s3_bucket" {
  description = "Bucket for Pi5 Docker volume backups"
  type        = string
  default     = "pi5-docker-backup"
}

variable "s3_access_key" {
  description = "Garage key id shared by the backup clients"
  type        = string
  sensitive   = true
}

variable "s3_secret_key" {
  description = "Garage secret key"
  type        = string
  sensitive   = true
}

variable "backup_schedule" {
  description = "Cron expression for backup schedule. Default is 3 AM daily — 1 hour after Velero's K3s backup."
  type        = string
  default     = "0 3 * * *"
}

variable "retention_days" {
  description = "Number of daily backups to retain in MinIO"
  type        = number
  default     = 7
}

variable "log_opts" {
  description = "Docker logging options (max-size / max-file). Matches the pattern used by all other Pi5 modules."
  type        = map(string)
  default = {
    "max-size" = "10m"
    "max-file" = "3"
  }
}
