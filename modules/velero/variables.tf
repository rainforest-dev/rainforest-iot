variable "namespace" {
  type    = string
  default = "velero"
}

variable "chart_version" {
  description = "Velero Helm chart version"
  type        = string
  default     = "12.0.1"
}

variable "s3_endpoint" {
  description = "S3 endpoint of Garage on the Mac Mini (LAN direct, not Tailscale)"
  type        = string
  default     = "http://192.168.0.126:9002"
}

variable "s3_region" {
  description = "Region the S3 server requires (Garage: garage)"
  type        = string
  default     = "garage"
}

variable "s3_bucket" {
  description = "Bucket for Velero backups"
  type        = string
  default     = "velero"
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
  description = "Cron schedule for daily backup"
  type        = string
  default     = "0 2 * * *"
}

variable "backup_ttl" {
  description = "How long to retain backups"
  type        = string
  default     = "168h0m0s"
}
