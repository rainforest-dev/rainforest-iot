output "release_name" {
  description = "Helm release name of the smartctl exporter"
  value       = helm_release.smartctl_exporter.name
}
