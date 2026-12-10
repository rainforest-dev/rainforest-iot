# SMART health of the Pi 5's NVMe (prometheus-community smartctl_exporter, official chart).
# The chart runs a privileged DaemonSet with the host's /dev and, with no device list,
# finds disks by `smartctl --scan`, which reports the NVMe and skips the SD card (no SMART).
# Its ServiceMonitor and PrometheusRule are picked up by kube-prometheus-stack, whose
# selectors match any label (*SelectorNilUsesHelmValues = false); the alerts are the
# chart's own defaults (media errors, critical warning, spare, status, temperature).
# Privileged is hardcoded in the chart's DaemonSet template: the documented exception to the
# repo's no-privileged rule (CLAUDE.md, Security Configuration).
resource "helm_release" "smartctl_exporter" {
  name       = "smartctl-exporter"
  repository = "https://prometheus-community.github.io/helm-charts"
  chart      = "prometheus-smartctl-exporter"
  version    = var.chart_version
  namespace  = var.namespace
  timeout    = 300

  values = [
    yamlencode({
      serviceMonitor = {
        enabled = true
      }
      prometheusRules = {
        enabled = true
      }
      resources = {
        requests = { cpu = "10m", memory = "32Mi" }
        limits   = { cpu = "200m", memory = "64Mi" }
      }
    })
  ]
}
