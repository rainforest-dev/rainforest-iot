terraform {
  required_providers {
    kubernetes = {
      source                = "hashicorp/kubernetes"
      version               = "~> 2.24"
      configuration_aliases = [kubernetes]
    }
    helm = {
      source                = "hashicorp/helm"
      version               = "~> 2.12"
      configuration_aliases = [helm]
    }
  }
}

# Grafana dashboards as ConfigMaps for sidecar auto-import

resource "kubernetes_config_map" "grafana_dashboard_pihole" {
  metadata {
    name      = "grafana-pihole-stats"
    namespace = var.namespace
    labels    = { grafana_dashboard = "1" }
  }
  data = {
    "pihole-stats.json" = file("${path.module}/dashboards/pihole-stats.json")
  }
}

resource "kubernetes_config_map" "grafana_dashboard_crowdsec" {
  metadata {
    name      = "grafana-crowdsec-events"
    namespace = var.namespace
    labels    = { grafana_dashboard = "1" }
  }
  data = {
    "crowdsec-events.json" = file("${path.module}/dashboards/crowdsec-events.json")
  }
}

resource "kubernetes_config_map" "grafana_dashboard_service_status" {
  metadata {
    name      = "grafana-service-status"
    namespace = var.namespace
    labels    = { grafana_dashboard = "1" }
  }
  data = {
    "service-status.json" = file("${path.module}/dashboards/service-status.json")
  }
}

resource "kubernetes_config_map" "grafana_dashboard_ai_automation" {
  metadata {
    name      = "grafana-ai-automation"
    namespace = var.namespace
    labels    = { grafana_dashboard = "1" }
  }
  data = {
    "ai-automation.json" = file("${path.module}/dashboards/ai-automation.json")
  }
}

resource "kubernetes_config_map" "grafana_dashboard_home_music" {
  metadata {
    name      = "grafana-home-music"
    namespace = var.namespace
    labels    = { grafana_dashboard = "1" }
  }
  data = {
    "home-music.json" = file("${path.module}/dashboards/home-music.json")
  }
}

resource "kubernetes_config_map" "grafana_dashboard_ha_security" {
  metadata {
    name      = "grafana-ha-security"
    namespace = var.namespace
    labels    = { grafana_dashboard = "1" }
  }
  data = {
    "ha-security.json" = file("${path.module}/dashboards/ha-security.json")
  }
}

resource "kubernetes_config_map" "grafana_dashboard_ha_home_comfort" {
  metadata {
    name      = "grafana-ha-home-comfort"
    namespace = var.namespace
    labels    = { grafana_dashboard = "1" }
  }
  data = {
    "ha-home-comfort.json" = file("${path.module}/dashboards/ha-home-comfort.json")
  }
}

resource "kubernetes_config_map" "grafana_dashboard_ha_robot_maid" {
  metadata {
    name      = "grafana-ha-robot-maid"
    namespace = var.namespace
    labels    = { grafana_dashboard = "1" }
  }
  data = {
    "ha-robot-maid.json" = file("${path.module}/dashboards/ha-robot-maid.json")
  }
}

resource "kubernetes_config_map" "grafana_dashboard_ha_daily_rhythm" {
  metadata {
    name      = "grafana-ha-daily-rhythm"
    namespace = var.namespace
    labels    = { grafana_dashboard = "1" }
  }
  data = {
    "ha-daily-rhythm.json" = file("${path.module}/dashboards/ha-daily-rhythm.json")
  }
}

resource "kubernetes_config_map" "grafana_dashboard_ha_maintenance_hub" {
  metadata {
    name      = "grafana-ha-maintenance-hub"
    namespace = var.namespace
    labels    = { grafana_dashboard = "1" }
  }
  data = {
    "ha-maintenance-hub.json" = file("${path.module}/dashboards/ha-maintenance-hub.json")
  }
}

resource "kubernetes_config_map" "grafana_dashboard_isp_network" {
  metadata {
    name      = "grafana-isp-network"
    namespace = var.namespace
    labels    = { grafana_dashboard = "1" }
  }
  data = {
    "isp-network.json" = file("${path.module}/dashboards/isp-network.json")
  }
}

resource "kubernetes_config_map" "grafana_dashboard_local_machines" {
  metadata {
    name      = "grafana-local-machines"
    namespace = var.namespace
    labels    = { grafana_dashboard = "1" }
  }
  data = {
    "local-machines.json" = file("${path.module}/dashboards/local-machines.json")
  }
}

resource "kubernetes_config_map" "grafana_dashboard_iphone" {
  metadata {
    name      = "grafana-iphone-network-battery"
    namespace = var.namespace
    labels    = { grafana_dashboard = "1" }
  }
  data = {
    "iphone-network-battery.json" = file("${path.module}/dashboards/iphone-network-battery.json")
  }
}

resource "kubernetes_config_map" "grafana_dashboard_tainan_nas" {
  metadata {
    name      = "grafana-tainan-nas"
    namespace = var.namespace
    labels    = { grafana_dashboard = "1" }
  }
  data = {
    "tainan-nas.json" = file("${path.module}/dashboards/tainan-nas.json")
  }
}


# Build the list of additional scrape job configs.
# All scrape targets use raw IPs — K3s CoreDNS cannot resolve .local mDNS hostnames.
locals {
  _resolved_ip = var.external_ip != "" ? var.external_ip : var.external_hostname

  _relabel_blackbox = [
    { source_labels = ["__address__"], target_label = "__param_target" },
    { source_labels = ["__param_target"], target_label = "instance" },
    { target_label = "__address__", replacement = "prometheus-prometheus-blackbox-exporter:9115" },
  ]

  # Note: mac-mini-docker (port 2375 dockerproxy) was removed — docker-socket-proxy
  # has no /metrics endpoint (403 on all non-Docker-API paths). Mac Mini telemetry
  # is handled by Grafana Alloy push → Pi Prometheus remote_write instead.
  # mac-mini-minio was removed — MinIO is ClusterIP-only on Mac Mini, unreachable
  # from Pi scraper. Alloy collects container/cluster metrics and pushes them.

  _base_scrape_jobs = [
    # Pi-hole Prometheus exporter sidecar (port 9617).
    # Replaces the old /admin/api.php job which returned JSON, not Prometheus text-format.
    {
      job_name        = "pihole-exporter"
      static_configs  = [{ targets = ["${local._resolved_ip}:9617"], labels = { instance = "raspberry-pi-5", service = "pihole" } }]
      metrics_path    = "/metrics"
      scrape_interval = "30s"
    },
    # Speedtest exporter — two WiFi sample points at different locations.
    # Both share one public IP, and Ookla refuses an IP that tests too often ("Limit reached: Too
    # many requests received"): 30m each (96 a day) got both blocked, while the Tainan exporter's
    # 24 a day is accepted. A refused test reports 0 for every metric, with speedtest_up = 0.
    # Use 'instance' label to compare locations.
    {
      job_name        = "speedtest"
      metrics_path    = "/metrics"
      scrape_interval = "2h"  # 24 tests a day for the two together; each uses ~200MB of bandwidth
      scrape_timeout  = "90s" # Speedtest takes up to 60s to complete
      static_configs = [{
        targets = [
          "${var.mac_mini_ip}:9798",
          # The NodePort, not the Service port: 9799 only exists inside the
          # cluster, so scraping the host on it silently never connected.
          "${local._resolved_ip}:30099",
        ]
        labels = { service = "speedtest" }
      }]
      relabel_configs = [
        {
          source_labels = ["__address__"]
          regex         = "${replace(var.mac_mini_ip, ".", "\\.")}:.*"
          target_label  = "instance"
          replacement   = "mac-mini"
        },
        {
          source_labels = ["__address__"]
          regex         = "${replace(local._resolved_ip, ".", "\\.")}:.*"
          target_label  = "instance"
          replacement   = "raspberry-pi"
        },
      ]
    },
    # CrowdSec IDS metrics (community bans + local decisions)
    {
      job_name        = "crowdsec"
      static_configs  = [{ targets = ["${local._resolved_ip}:6060"], labels = { instance = "raspberry-pi-5", service = "crowdsec" } }]
      metrics_path    = "/metrics"
      scrape_interval = "30s"
    },
    # Blackbox Exporter — HTTP synthetic monitoring
    {
      job_name        = "blackbox-http"
      metrics_path    = "/probe"
      params          = { module = ["http_2xx"] }
      static_configs  = [{ targets = var.blackbox_http_targets }]
      relabel_configs = local._relabel_blackbox
    },
    # Blackbox Exporter — ICMP ping probes
    {
      job_name        = "blackbox-icmp"
      metrics_path    = "/probe"
      params          = { module = ["icmp"] }
      static_configs  = [{ targets = var.blackbox_icmp_targets }]
      relabel_configs = local._relabel_blackbox
    },
    # Blackbox Exporter — MCP OAuth gateway liveness
    # Probes /.well-known/oauth-authorization-server which returns 200 without auth.
    # A 200 here confirms the Cloudflare Worker + tunnel routing stack is healthy end-to-end.
    {
      job_name        = "blackbox-mcp"
      metrics_path    = "/probe"
      params          = { module = ["http_2xx"] }
      static_configs  = [{ targets = [for t in var.blackbox_mcp_targets : "${t}/.well-known/oauth-authorization-server"] }]
      relabel_configs = local._relabel_blackbox
    },
  ]

  # Home Assistant job is optional — requires a long-lived token + HA Prometheus integration enabled.
  _ha_scrape_job = var.homeassistant_token != "" ? [{
    job_name        = "homeassistant"
    static_configs  = [{ targets = ["${local._resolved_ip}:8123"] }]
    metrics_path    = "/api/prometheus"
    authorization   = { credentials = var.homeassistant_token }
    scrape_interval = "60s"
  }] : []

  _all_scrape_jobs = concat(local._base_scrape_jobs, local._ha_scrape_job)
}

# Create Secret for additional scrape configs (Prometheus operator expects Secret, not ConfigMap)
resource "kubernetes_secret" "prometheus_additional_scrape_configs" {
  metadata {
    name      = "additional-scrape-configs"
    namespace = var.namespace
  }

  data = {
    # yamlencode generates guaranteed-valid YAML, avoiding the whitespace-stripping
    # issues that Terraform templatefile %{~ for ~} loops cause in YAML list contexts.
    "prometheus-additional.yaml" = yamlencode(local._all_scrape_jobs)
  }

  type = "Opaque"
}

locals {
  hermes_alerts_enabled    = nonsensitive(var.hermes_alert_webhook_secret != "") && var.hermes_alert_webhook_url != ""
  hermes_alert_secret_name = "hermes-alert-webhook"

  # Alerts worth interrupting someone for. The second list is warning severity, but each means
  # something is broken and silent.
  paging_matchers = [
    ["severity=\"critical\""],
    ["alertname=~\"SystemdUnitFailed|CrowdSecAcquisitionStalled|RemoteSiteHostDown|SiteBackupStale|SiteBackupMissing|TimeMachineUnreadable|VeleroBackupStale|VeleroBackupMissing|TainanACDryTooLong|TainanHAMetricsMissing|MiniDiskLow|HomelabVolumeLow|ModelPriceCheckStopped|ModelPriceCheckMissing\""],
  ]
}

resource "kubernetes_secret" "hermes_alert_webhook" {
  count = local.hermes_alerts_enabled ? 1 : 0

  metadata {
    name      = local.hermes_alert_secret_name
    namespace = var.namespace
  }

  data = {
    token = var.hermes_alert_webhook_secret
  }

  type = "Opaque"
}

# Install kube-prometheus-stack via Helm
resource "helm_release" "prometheus_stack" {
  name       = "prometheus"
  repository = "https://prometheus-community.github.io/helm-charts"
  chart      = "kube-prometheus-stack"
  version    = var.chart_version
  namespace  = var.namespace
  timeout    = 600 # 10 min — Pi 5 needs extra time to pull/roll pods

  # Pi 5 optimized values
  values = [
    yamlencode({
      # Prometheus configuration
      prometheus = {
        prometheusSpec = {
          enableRemoteWriteReceiver = true

          # Add pod labels for Homepage integration
          podMetadata = {
            labels = {
              app = "prometheus"
            }
          }

          # Resource limits for Pi 5
          resources = {
            requests = {
              cpu    = var.prometheus_cpu_request
              memory = var.prometheus_memory_request
            }
            limits = {
              cpu    = var.prometheus_cpu_limit
              memory = var.prometheus_memory_limit
            }
          }

          # Storage configuration
          # Whichever limit is hit first applies. The size cap keeps the TSDB inside its
          # volume: local-path neither enforces nor expands a PVC.
          retention     = var.prometheus_retention
          retentionSize = var.prometheus_retention_size
          storageSpec = {
            volumeClaimTemplate = {
              spec = {
                storageClassName = var.storage_class
                accessModes      = ["ReadWriteOnce"]
                resources = {
                  requests = {
                    storage = var.prometheus_storage_size
                  }
                }
              }
            }
          }

          # Additional scrape configs for comprehensive monitoring
          additionalScrapeConfigsSecret = {
            enabled = true
            name    = kubernetes_secret.prometheus_additional_scrape_configs.metadata[0].name
            key     = "prometheus-additional.yaml"
          }

          # External access
          serviceMonitorSelectorNilUsesHelmValues = false
          podMonitorSelectorNilUsesHelmValues     = false
          ruleSelectorNilUsesHelmValues           = false

          # Enable external URL access
          externalUrl = "http://${var.external_hostname}:${var.prometheus_port}"
        }

        service = {
          type     = "NodePort"
          nodePort = var.prometheus_port
        }
      }

      # Grafana configuration
      grafana = {
        enabled = var.grafana_enabled

        # Pin Grafana 13.1.1 explicitly — chart 87.19.0 bundles 13.x, but we must
        # avoid 13.0.0 (a storage-migration bug can lose dashboards; fixed in 13.0.1+).
        image = {
          tag = "13.1.1"
        }

        # Add pod labels for Homepage integration
        podLabels = {
          app = "grafana"
        }

        # Resource limits
        resources = {
          requests = {
            cpu    = var.grafana_cpu_request
            memory = var.grafana_memory_request
          }
          limits = {
            cpu    = var.grafana_cpu_limit
            memory = var.grafana_memory_limit
          }
        }

        # Admin credentials
        adminPassword = var.grafana_admin_password

        # Persistence
        persistence = {
          enabled          = true
          storageClassName = var.storage_class
          size             = var.grafana_storage_size
        }

        # Service configuration
        service = {
          type     = "NodePort"
          nodePort = var.grafana_port
        }

        # Default dashboards (disabled — Kubernetes/* and Node Exporter/* defaults add clutter)
        defaultDashboardsEnabled = false

        # Additional data sources
        additionalDataSources = concat(var.grafana_additional_datasources, [
          {
            name      = "Loki"
            type      = "loki"
            url       = "http://loki-logs:3100" # Service of the loki-logs release (modules/loki)
            access    = "proxy"
            isDefault = false
          }
        ])

        # Grafana configuration
        "grafana.ini" = {
          server = {
            root_url = "http://${var.external_hostname}:${var.grafana_port}"
          }
          "auth.anonymous" = {
            enabled = false
          }
          security = {
            admin_user = "admin"
            # admin_password is set via the top-level adminPassword value (K8s secret)
            # Setting it here too triggers kube-prometheus-stack's assertNoLeakedSecrets check
          }
        }

        # Sidecar resource limits
        sidecar = {
          dashboards = {
            enabled = true
            label   = "grafana_dashboard"
            resources = {
              requests = {
                cpu    = "50m"
                memory = "64Mi"
              }
              limits = {
                cpu    = "100m"
                memory = "128Mi"
              }
            }
          }
          datasources = {
            resources = {
              requests = {
                cpu    = "50m"
                memory = "64Mi"
              }
              limits = {
                cpu    = "100m"
                memory = "128Mi"
              }
            }
          }
        }

        # Init container resource limits
        initChownData = {
          resources = {
            requests = {
              cpu    = "50m"
              memory = "64Mi"
            }
            limits = {
              cpu    = "100m"
              memory = "128Mi"
            }
          }
        }
      }

      # AlertManager configuration
      alertmanager = {
        enabled = var.alertmanager_enabled

        # Routing. Alertmanager runs on the Pi, so the phone path (Home Assistant,
        # also on the Pi) keeps working when the Mac is down. Everything not routed
        # here still reaches the Obsidian daily note through the n8n poller.
        config = var.ha_alert_webhook_id == "" ? null : {
          global = {
            resolve_timeout = "5m"
          }
          route = {
            receiver        = "null"
            group_by        = ["alertname", "instance"]
            group_wait      = "30s"
            group_interval  = "5m"
            repeat_interval = "6h"
            routes = concat(
              [{
                # Always firing by design: never page.
                receiver = "null"
                matchers = ["alertname=~\"Watchdog|InfoInhibitor\""]
              }],
              # The agent sees the same alerts as the phone, once a day at most per alert, and
              # `continue` keeps the phone push below independent of it: Hermes runs on the Mac.
              local.hermes_alerts_enabled ? [for matchers in local.paging_matchers : {
                receiver        = "hermes"
                matchers        = matchers
                continue        = true
                repeat_interval = "24h"
              }] : [],
              [for matchers in local.paging_matchers : {
                receiver = "ha-push"
                matchers = matchers
              }],
            )
          }
          receivers = concat([
            { name = "null" },
            {
              name = "ha-push"
              webhook_configs = [{
                url           = "http://${local._resolved_ip}:8123/api/webhook/${var.ha_alert_webhook_id}"
                send_resolved = true
                max_alerts    = 5
              }]
            },
            ], local.hermes_alerts_enabled ? [{
              # Hermes has no generic bearer scheme; its `gitlab` one is a plain shared secret in
              # this header, which Alertmanager can send without a relay in between.
              name = "hermes"
              webhook_configs = [{
                url           = var.hermes_alert_webhook_url
                send_resolved = false
                max_alerts    = 5
                http_config = {
                  http_headers = {
                    # Not `secrets`: prometheus-operator 0.92 writes those out as a literal "<secret>".
                    "X-Gitlab-Token" = { files = ["/etc/alertmanager/secrets/${local.hermes_alert_secret_name}/token"] }
                  }
                }
              }]
          }] : [])
        }

        alertmanagerSpec = {
          secrets = kubernetes_secret.hermes_alert_webhook[*].metadata[0].name

          # Add pod labels for Homepage integration
          podMetadata = {
            labels = {
              app = "alertmanager"
            }
          }

          resources = {
            requests = {
              cpu    = var.alertmanager_cpu_request
              memory = var.alertmanager_memory_request
            }
            limits = {
              cpu    = var.alertmanager_cpu_limit
              memory = var.alertmanager_memory_limit
            }
          }

          storage = {
            volumeClaimTemplate = {
              spec = {
                storageClassName = var.storage_class
                accessModes      = ["ReadWriteOnce"]
                resources = {
                  requests = {
                    storage = var.alertmanager_storage_size
                  }
                }
              }
            }
          }

          externalUrl = "http://${var.external_hostname}:${var.alertmanager_port}"
        }

        service = {
          type     = "NodePort"
          nodePort = var.alertmanager_port
        }
      }

      # Node Exporter configuration
      nodeExporter = {
        enabled = var.node_exporter_enabled
      }

      # extraArgs replaces the subchart's default list, so its two filesystem
      # excludes are repeated verbatim.
      # Resources must sit under the subchart key; nodeExporter.resources was
      # ignored, so the pod ran with a 200m CPU limit and was throttled on
      # 44% of CFS periods while each scrape burst through the systemd
      # collector (CPUThrottlingHigh). Average use is about 5m.
      "prometheus-node-exporter" = {
        resources = {
          requests = {
            cpu    = "20m"
            memory = "32Mi"
          }
          limits = {
            cpu    = "500m"
            memory = "128Mi"
          }
        }
        extraArgs = [
          "--collector.filesystem.mount-points-exclude=^/(dev|proc|sys|run/containerd/.+|var/lib/docker/.+|var/lib/kubelet/.+)($|/)",
          "--collector.filesystem.fs-types-exclude=^(autofs|binfmt_misc|bpf|cgroup2?|configfs|debugfs|devpts|devtmpfs|fusectl|hugetlbfs|iso9660|mqueue|nsfs|overlay|proc|procfs|pstore|rpc_pipefs|securityfs|selinuxfs|squashfs|sysfs|tracefs|erofs)$",
          "--collector.systemd",
          "--collector.systemd.unit-include=.+\\.service",
        ]
        extraHostVolumeMounts = [
          {
            name      = "dbus"
            hostPath  = "/var/run/dbus/system_bus_socket"
            mountPath = "/var/run/dbus/system_bus_socket"
            type      = "Socket"
            readOnly  = true
          }
        ]
      }

      # Kube State Metrics configuration
      kubeStateMetrics = {
        enabled = var.kube_state_metrics_enabled

        resources = {
          requests = {
            cpu    = "50m"
            memory = "64Mi"
          }
          limits = {
            cpu    = "100m"
            memory = "128Mi"
          }
        }
      }

      # Blackbox Exporter for HTTP health checks
      "prometheus-blackbox-exporter" = {
        enabled = true

        resources = {
          requests = {
            cpu    = "50m"
            memory = "32Mi"
          }
          limits = {
            cpu    = "100m"
            memory = "64Mi"
          }
        }

        config = {
          modules = {
            http_2xx = {
              prober  = "http"
              timeout = "5s"
              http = {
                valid_status_codes    = []
                valid_http_versions   = ["HTTP/1.1", "HTTP/2.0"]
                follow_redirects      = true
                preferred_ip_protocol = "ip4"
              }
            }
          }
        }
      }

      # Admission webhook configuration with resource limits
      prometheusOperator = {
        admissionWebhooks = {
          patch = {
            resources = {
              requests = {
                cpu    = "10m"
                memory = "32Mi"
              }
              limits = {
                cpu    = "50m"
                memory = "64Mi"
              }
            }
          }
        }
        resources = {
          requests = {
            cpu    = "50m"
            memory = "64Mi"
          }
          limits = {
            cpu    = "100m"
            memory = "128Mi"
          }
        }
        # config-reloader sidecar limits — required when ResourceQuota mandates limits on all containers
        configReloaderResources = {
          requests = {
            cpu    = "10m"
            memory = "32Mi"
          }
          limits = {
            cpu    = "50m"
            memory = "64Mi"
          }
        }
      }

      # Blackbox probes have no default rule in kube-prometheus-stack, so a public
      # endpoint could go down silently. probe_success is emitted per target by the
      # blackbox exporter.
      additionalPrometheusRulesMap = {
        fleet-rules = {
          groups = [
            {
              name     = "fleet"
              interval = "60s"
              rules    = local.fleet_rules
            }
          ]
        }

        blackbox-rules = {
          groups = [
            {
              name = "blackbox"
              rules = [
                {
                  alert = "BlackboxProbeFailed"
                  expr  = "probe_success == 0"
                  for   = "5m"
                  labels = {
                    severity = "warning"
                  }
                  annotations = {
                    summary = "Probe failing for {{ $labels.instance }}"
                  }
                }
              ]
            }
          ]
        }

        # Homelab host/service alerts. These previously lived in a plain ConfigMap
        # labelled role=alert-rules, which the Prometheus Operator never reads —
        # it only picks up PrometheusRule CRDs, so they never loaded. Rules that
        # duplicated kube-prometheus-stack built-ins were dropped rather than ported.
        homelab-rules = {
          groups = [
            {
              name = "homelab.rules"
              rules = [
                {
                  alert = "HighCPUUsage"
                  expr  = "100 - (avg by(instance) (irate(node_cpu_seconds_total{mode=\"idle\"}[5m])) * 100) > 80"
                  for   = "5m"
                  labels = {
                    severity = "warning"
                  }
                  annotations = {
                    summary     = "High CPU usage detected"
                    description = "CPU usage is above 80% for more than 5 minutes on {{ $labels.instance }}"
                  }
                },
                {
                  alert = "HighMemoryUsage"
                  expr  = "(1 - (node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes)) * 100 > 85"
                  for   = "5m"
                  labels = {
                    severity = "warning"
                  }
                  annotations = {
                    summary     = "High memory usage detected"
                    description = "Memory usage is above 85% for more than 5 minutes on {{ $labels.instance }}"
                  }
                },
                {
                  alert = "HomelabServiceDown"
                  expr  = "up{job=~\"mac-mini-.*|pi-hole\"} == 0"
                  for   = "2m"
                  labels = {
                    severity = "warning"
                  }
                  annotations = {
                    summary     = "Homelab service is down"
                    description = "Homelab service {{ $labels.job }} is not responding"
                  }
                },
                {
                  alert = "SystemdUnitFailed"
                  expr  = "node_systemd_unit_state{state=\"failed\"} == 1"
                  for   = "15m"
                  labels = {
                    severity = "warning"
                  }
                  annotations = {
                    summary     = "systemd unit {{ $labels.name }} failed"
                    description = "{{ $labels.name }} on {{ $labels.instance }} has been in the failed state for 15 minutes"
                  }
                },
                {
                  alert = "VeleroBackupStale"
                  expr  = "time() - velero_backup_last_successful_timestamp{schedule=\"velero-daily-full-backup\"} > 26 * 3600"
                  for   = "30m"
                  labels = {
                    severity = "warning"
                  }
                  annotations = {
                    summary     = "No good Velero k3s backup for over 26 h"
                    description = "velero-daily-full-backup last succeeded {{ $value | humanizeDuration }} ago; Velero does not retry, so check that Garage on the Mac was reachable at the scheduled time"
                  }
                },
                {
                  alert = "VeleroBackupMissing"
                  expr  = "absent_over_time(velero_backup_last_successful_timestamp{schedule=\"velero-daily-full-backup\"}[26h])"
                  for   = "30m"
                  labels = {
                    severity = "warning"
                  }
                  annotations = {
                    summary     = "No Velero backup metric for 26 h"
                    description = "Prometheus is not scraping Velero, or Velero has no successful backup since it started"
                  }
                },
                {
                  alert = "CrowdSecAcquisitionStalled"
                  expr  = "sum(rate(cs_journalctlsource_hits_total[30m])) == 0 or absent(cs_journalctlsource_hits_total)"
                  for   = "30m"
                  labels = {
                    severity = "warning"
                  }
                  annotations = {
                    summary     = "CrowdSec is reading no logs"
                    description = "No journald lines reached CrowdSec for 30 minutes; local intrusion detection is blind"
                  }
                },
                {
                  alert = "TaipeiSpeedtestSlow"
                  # A failed test reports 0, so "> 0" drops an instance with no successful test in the window.
                  expr = "max_over_time(speedtest_download_bits_per_second{site=\"\", instance=~\"raspberry-pi|mac-mini\"}[7h]) < 50e6 > 0"
                  for  = "10m"
                  labels = {
                    severity = "warning"
                  }
                  annotations = {
                    summary     = "{{ $labels.instance }} download below 50 Mbps for 7 h"
                    description = "No speed test from {{ $labels.instance }} in the last 7 hours reached 50 Mbps (best {{ $value | humanize }}bps); if only the Pi is slow, its Wi-Fi link is likely stuck, so reconnect wlan0"
                  }
                }
              ]
            }
          ]
        }

        # The gauges come from scripts/usage/price_check.py in the Obsidian vault, sent by the hourly
        # usage job through Alloy. They are pushed every few minutes, so the range bridges missed runs.
        model-price-rules = {
          groups = [
            {
              name = "model-prices"
              rules = [
                {
                  alert = "ModelUnpriced"
                  expr  = "last_over_time(loop_model_unpriced[1h]) == 1"
                  for   = "15m"
                  labels = {
                    severity = "warning"
                  }
                  annotations = {
                    summary     = "No price for {{ $labels.model }}"
                    description = "{{ $labels.machine }} used {{ $labels.model }} in the last 7 days, and model-rates.json has no row for it, so its cost is a guess"
                  }
                },
                {
                  alert = "ModelPriceDiffers"
                  expr  = "last_over_time(loop_model_price_differs[1h]) == 1"
                  for   = "15m"
                  labels = {
                    severity = "warning"
                  }
                  annotations = {
                    summary     = "Price of {{ $labels.model }} differs from LiteLLM"
                    description = "Check the vendor's price page, then correct model-rates.json or list LiteLLM's row as wrong in price_check.py"
                  }
                },
                {
                  alert = "ModelPriceCheckStopped"
                  expr  = "time() - last_over_time(loop_price_check_last_success_seconds[1h]) > 8 * 86400"
                  for   = "1h"
                  labels = {
                    severity = "warning"
                  }
                  annotations = {
                    summary     = "Weekly model price check stopped on {{ $labels.machine }}"
                    description = "It last succeeded {{ $value | humanizeDuration }} ago; the error is in price-check.json in the usage directory"
                  }
                },
                {
                  alert = "ModelPriceCheckMissing"
                  expr  = "absent_over_time(loop_price_check_last_success_seconds[1d])"
                  for   = "1h"
                  labels = {
                    severity = "warning"
                  }
                  annotations = {
                    summary     = "No model price check metric for a day"
                    description = "The hourly usage job on the Mac mini stopped, cannot reach the collector, or its weekly check has never succeeded"
                  }
                }
              ]
            }
          ]
        }

        remote-site-rules = {
          groups = [
            {
              name = "remote-sites"
              rules = [
                {
                  alert = "RemoteSiteSilent"
                  expr  = "group by (site) (max_over_time(up{site=~\".+\"}[7d])) unless group by (site) (up{site=~\".+\"})"
                  for   = "5m"
                  labels = {
                    severity = "critical"
                  }
                  annotations = {
                    summary     = "No metrics from {{ $labels.site }}"
                    description = "{{ $labels.site }} stopped pushing metrics: power, WAN or the NAS collector is down"
                  }
                },
                {
                  alert = "RemoteSiteHostDown"
                  expr  = "up{job=\"site-node\"} == 0"
                  for   = "10m"
                  labels = {
                    severity = "warning"
                  }
                  annotations = {
                    summary     = "{{ $labels.instance }} unreachable at {{ $labels.site }}"
                    description = "The site collector could not scrape node_exporter on {{ $labels.instance }} for 10 minutes"
                  }
                },
                {
                  alert = "SiteBackupStale"
                  # One failed scrape marks the series stale, which resolved the alert and sent it again
                  # half an hour later: the mini's node_exporter misses scrapes, mostly during Time Machine runs.
                  expr = "time() - last_over_time(backup_last_success_timestamp_seconds[30m]) > 26 * 3600"
                  for  = "30m"
                  labels = {
                    severity = "warning"
                  }
                  annotations = {
                    summary     = "No good {{ $labels.backup }} backup at {{ $labels.site }} for over 26 h"
                    description = "The nightly {{ $labels.backup }} backup at {{ $labels.site }} last succeeded {{ $value | humanizeDuration }} ago"
                  }
                },
                {
                  alert = "SiteBackupMissing"
                  expr  = "absent_over_time(backup_last_success_timestamp_seconds{site=\"tainan\", backup=\"ha-rpi4\"}[26h])"
                  for   = "30m"
                  labels = {
                    severity = "warning"
                  }
                  annotations = {
                    summary     = "No {{ $labels.backup }} backup metric from {{ $labels.site }} for 26 h"
                    description = "backup_last_success_timestamp_seconds has not arrived: the pull never succeeded, the .prom file is gone, or the site Alloy cannot read textfile_dir"
                  }
                },
                {
                  # SiteBackupStale only sees a time that exists. This covers macOS refusing the
                  # read (rainforest-homelab modules/docker-stats-metrics).
                  alert = "TimeMachineUnreadable"
                  expr  = "homelab_time_machine_readable == 0"
                  for   = "1h"
                  labels = {
                    severity = "warning"
                  }
                  annotations = {
                    summary     = "Cannot read the Mac mini's Time Machine status"
                    description = "The mini's collector has not found a last good backup time for an hour, so a stale backup would go unnoticed"
                  }
                },
                {
                  alert = "RemoteSiteISPPacketLoss"
                  expr  = "1 - avg by (site) (avg_over_time(probe_success{job=\"isp_icmp\"}[10m])) > 0.05"
                  for   = "10m"
                  labels = {
                    severity = "warning"
                  }
                  annotations = {
                    summary     = "ISP packet loss at {{ $labels.site }}"
                    description = "More than 5% of pings beyond the WAN failed over 10 minutes at {{ $labels.site }}"
                  }
                },
                {
                  alert = "TainanISPBelowPlan"
                  expr  = "max_over_time(speedtest_download_bits_per_second{site=\"tainan\"}[3h]) < 350e6 or max_over_time(speedtest_upload_bits_per_second{site=\"tainan\"}[3h]) < 350e6"
                  for   = "10m"
                  labels = {
                    severity = "warning"
                  }
                  annotations = {
                    summary     = "Tainan HiNet line below 350 Mbps"
                    description = "No speed test in the last 3 hours reached 350 Mbps on the 500/500 plan"
                  }
                },
                {
                  # The closet automation ends every dry run within 1 h. This runs on the
                  # Pi 5 in Taipei and pages through the Taipei HA, so it still works when
                  # the Tainan Pi 4 or its HA is down.
                  alert = "TainanACDryTooLong"
                  expr  = "min_over_time(hass_climate_mode{site=\"tainan\", entity=\"climate.leng_qi_ji\", mode=\"dry\"}[90m]) == 1"
                  for   = "5m"
                  labels = {
                    severity = "warning"
                  }
                  annotations = {
                    summary     = "Tainan AC in dry mode for over 90 minutes"
                    description = "climate.leng_qi_ji has been in dry mode for 90 minutes; the closet automation should have stopped it within 1 hour"
                  }
                },
                {
                  alert = "TainanHAMetricsMissing"
                  expr  = "up{job=\"homeassistant\", site=\"tainan\"} == 0 or absent_over_time(hass_climate_mode{site=\"tainan\", entity=\"climate.leng_qi_ji\"}[15m])"
                  for   = "15m"
                  labels = {
                    severity = "warning"
                  }
                  annotations = {
                    summary     = "No Home Assistant metrics from Tainan"
                    description = "The NAS collector cannot scrape the Tainan HA, or it stopped exporting the AC: the closet automation may be down, and an AC it started is not being watched"
                  }
                },
                {
                  alert = "RemoteSiteRaidNotNormal"
                  expr  = "raidStatus{site=~\".+\"} != 1"
                  for   = "5m"
                  labels = {
                    severity = "critical"
                  }
                  annotations = {
                    summary     = "RAID {{ $labels.raidName }} not normal at {{ $labels.site }}"
                    description = "Synology raidStatus is {{ $value }} (1 = Normal)"
                  }
                },
                {
                  alert = "RemoteSiteDiskNotNormal"
                  expr  = "diskStatus{site=~\".+\"} != 1"
                  for   = "5m"
                  labels = {
                    severity = "critical"
                  }
                  annotations = {
                    summary     = "Disk {{ $labels.diskID }} not normal at {{ $labels.site }}"
                    description = "Synology diskStatus is {{ $value }} (1 = Normal)"
                  }
                },
                {
                  alert = "RemoteSiteDiskHot"
                  expr  = "diskTemperature{site=~\".+\"} > 55"
                  for   = "15m"
                  labels = {
                    severity = "warning"
                  }
                  annotations = {
                    summary     = "Disk {{ $labels.diskID }} at {{ $value }}°C at {{ $labels.site }}"
                    description = "Synology disk temperature above 55°C for 15 minutes"
                  }
                },
                {
                  # Early warning before DSM flips diskStatus: any reallocated, pending or
                  # uncorrectable sector. The attribute name and device are separate SNMP series,
                  # joined on diskSMARTInfoIndex. All four were 0 on both disks on 2026-12-10.
                  alert = "RemoteSiteDiskSmartSectors"
                  expr  = "(diskSMARTAttrRaw{site=~\".+\"} * on(instance, diskSMARTInfoIndex) group_left(diskSMARTAttrName) diskSMARTAttrName{diskSMARTAttrName=~\"Reallocated_Sector_Ct|Current_Pending_Sector|Offline_Uncorrectable|Reported_Uncorrect\"} * on(instance, diskSMARTInfoIndex) group_left(diskSMARTInfoDevName) diskSMARTInfoDevName) > 0"
                  for   = "30m"
                  labels = {
                    severity = "warning"
                  }
                  annotations = {
                    summary     = "{{ $labels.diskSMARTInfoDevName }} {{ $labels.diskSMARTAttrName }} = {{ $value }} at {{ $labels.site }}"
                    description = "A NAS disk reports bad sectors; back up and plan a replacement before the RAID degrades"
                  }
                }
              ]
            },
            {
              # Free space. The chart's NodeFilesystem* alerts only select job="node-exporter" (this
              # Pi), so nothing covered the Mac mini, its T7, the NAS or the Tainan Pi: the mini
              # reached 97% used on 2026-12-22 without an alert. Bytes for the mini, because macOS
              # starts killing Tailscale at about 12 GB free whatever the disk size.
              name = "disk-space.rules"
              rules = [
                {
                  alert = "MiniDiskLow"
                  expr  = "last_over_time(node_filesystem_avail_bytes{job=\"mac-mini-node\",mountpoint=\"/System/Volumes/Data\"}[30m]) < 25e9"
                  for   = "15m"
                  labels = {
                    severity = "warning"
                  }
                  annotations = {
                    summary     = "Mac mini internal disk has {{ $value | humanize }}B free"
                    description = "Under 25 GB free for 15 minutes. Usual causes: agent worktrees, dev caches, the Photos export, and local Time Machine snapshots that hold deleted files"
                  }
                },
                {
                  alert = "MiniDiskCritical"
                  expr  = "last_over_time(node_filesystem_avail_bytes{job=\"mac-mini-node\",mountpoint=\"/System/Volumes/Data\"}[30m]) < 15e9"
                  for   = "5m"
                  labels = {
                    severity = "critical"
                  }
                  annotations = {
                    summary     = "Mac mini internal disk has only {{ $value | humanize }}B free"
                    description = "macOS starts killing Tailscale at about 12 GB free. Pause the Photos export if it is running, then free space"
                  }
                },
                {
                  # raidFreeSize also reports the storage pool, which is always fully allocated to
                  # its volume, so only Volume rows count.
                  alert = "HomelabVolumeLow"
                  expr  = "100 * node_filesystem_avail_bytes{job=\"mac-mini-node\",mountpoint=~\"/Volumes/Samsung T7.*\"} / node_filesystem_size_bytes < 10 or 100 * node_filesystem_avail_bytes{job=\"site-node\",mountpoint=\"/\"} / node_filesystem_size_bytes < 10 or 100 * raidFreeSize{job=\"snmp\",raidName=~\"Volume.*\"} / raidTotalSize < 10"
                  for   = "30m"
                  labels = {
                    severity = "warning"
                  }
                  annotations = {
                    summary     = "{{ or $labels.raidName $labels.mountpoint }} on {{ or $labels.target $labels.machine $labels.instance }} has {{ $value | printf \"%.1f\" }}% free"
                    description = "Less than 10% free for 30 minutes. If this is the T7: it holds Docker's disk image, and a full T7 turns every container's disk read-only"
                  }
                }
              ]
            },
            {
              # The Mac mini's Docker Desktop Kubernetes, pushed here by Grafana's k8s-monitoring
              # chart (rainforest-homelab modules/k8s-monitoring) with cluster="rainforest-mini".
              # Its Docker VM's memory is covered by HighMemoryUsage above, through node-exporter.
              name = "rainforest-mini-k8s.rules"
              rules = [
                {
                  alert = "MiniK8sMetricsMissing"
                  expr  = "absent_over_time(up{cluster=\"rainforest-mini\",job=\"integrations/kubernetes/kube-state-metrics\"}[15m])"
                  for   = "5m"
                  labels = {
                    severity = "warning"
                  }
                  annotations = {
                    summary     = "No Kubernetes metrics from the Mac mini for 15 minutes"
                    description = "kube-state-metrics on rainforest-mini stopped reporting: Docker Desktop, its Kubernetes or the k8s-monitoring collector is down, or the Mac cannot reach the Pi"
                  }
                },
                {
                  alert = "MiniPodOOMKilled"
                  expr  = "increase(kube_pod_container_status_restarts_total{cluster=\"rainforest-mini\"}[15m]) > 0 and on(namespace, pod, container) kube_pod_container_status_last_terminated_reason{cluster=\"rainforest-mini\",reason=\"OOMKilled\"} == 1"
                  labels = {
                    severity = "warning"
                  }
                  annotations = {
                    summary     = "{{ $labels.namespace }}/{{ $labels.pod }} was OOM-killed on the Mac mini"
                    description = "Container {{ $labels.container }} restarted after running out of memory; check its limit and the Docker Desktop VM memory"
                  }
                },
                {
                  alert = "MiniPodCrashLooping"
                  expr  = "increase(kube_pod_container_status_restarts_total{cluster=\"rainforest-mini\"}[30m]) > 3"
                  for   = "5m"
                  labels = {
                    severity = "warning"
                  }
                  annotations = {
                    summary     = "{{ $labels.namespace }}/{{ $labels.pod }} keeps restarting on the Mac mini"
                    description = "Container {{ $labels.container }} restarted {{ $value | humanize }} times in 30 minutes"
                  }
                },
                {
                  alert = "MiniWorkloadUnavailable"
                  expr  = "kube_deployment_status_replicas_available{cluster=\"rainforest-mini\"} < kube_deployment_spec_replicas{cluster=\"rainforest-mini\"} or kube_statefulset_status_replicas_ready{cluster=\"rainforest-mini\"} < kube_statefulset_replicas{cluster=\"rainforest-mini\"}"
                  for   = "15m"
                  labels = {
                    severity = "warning"
                  }
                  annotations = {
                    summary     = "{{ $labels.namespace }}/{{ $labels.deployment }}{{ $labels.statefulset }} is not fully available on the Mac mini"
                    description = "Fewer replicas ready than wanted for 15 minutes"
                  }
                }
              ]
            }
          ]
        }
      }

      # Disable components that are too heavy for Pi
      kubeEtcd = {
        enabled = false
      }
      kubeControllerManager = {
        enabled = false
      }
      kubeScheduler = {
        enabled = false
      }
      kubeProxy = {
        enabled = false
      }
    })
  ]

  depends_on = [kubernetes_secret.prometheus_additional_scrape_configs]
}

# ---------------------------------------------------------------------------
# Standalone blackbox exporter
#
# The kube-prometheus-stack Helm subchart (prometheus-blackbox-exporter) was
# added to the Helm values AFTER the chart was first deployed (277 days ago),
# so it was never rolled out via Helm.  These three resources mirror what was
# deployed imperatively via `kubectl apply` so that Terraform owns the
# lifecycle going forward.  Import them with:
#   terraform import 'module.prometheus_stack[0].kubernetes_config_map.blackbox_exporter_config' 'monitoring/blackbox-exporter-config'
#   terraform import 'module.prometheus_stack[0].kubernetes_deployment.blackbox_exporter'        'monitoring/prometheus-prometheus-blackbox-exporter'
#   terraform import 'module.prometheus_stack[0].kubernetes_service.blackbox_exporter'           'monitoring/prometheus-prometheus-blackbox-exporter'
# ---------------------------------------------------------------------------

resource "kubernetes_config_map" "blackbox_exporter_config" {
  metadata {
    name      = "blackbox-exporter-config"
    namespace = var.namespace
    labels = {
      app = "blackbox-exporter"
    }
  }

  data = {
    # icmp probe uses preferred_ip_protocol: ip4 to avoid IPv6 issues on Pi.
    # valid_status_codes: [] means Prometheus uses its default (2xx).
    "config.yml" = <<-YAML
      modules:
        http_2xx:
          prober: http
          timeout: 10s
          http:
            preferred_ip_protocol: ip4
            valid_status_codes: []
        icmp:
          prober: icmp
          timeout: 10s
          icmp:
            preferred_ip_protocol: ip4
    YAML
  }
}

resource "kubernetes_deployment" "blackbox_exporter" {
  metadata {
    name      = "prometheus-prometheus-blackbox-exporter"
    namespace = var.namespace
    labels = {
      app = "blackbox-exporter"
    }
  }

  spec {
    replicas = 1

    selector {
      match_labels = {
        app = "blackbox-exporter"
      }
    }

    template {
      metadata {
        labels = {
          app = "blackbox-exporter"
        }
      }

      spec {
        container {
          name  = "blackbox-exporter"
          image = "prom/blackbox-exporter:v0.25.0"
          args  = ["--config.file=/etc/blackbox_exporter/config.yml"]

          port {
            name           = "http"
            container_port = 9115
          }

          resources {
            requests = {
              cpu    = "20m"
              memory = "32Mi"
            }
            limits = {
              cpu    = "100m"
              memory = "64Mi"
            }
          }

          volume_mount {
            name       = "config"
            mount_path = "/etc/blackbox_exporter"
          }
        }

        volume {
          name = "config"
          config_map {
            name = kubernetes_config_map.blackbox_exporter_config.metadata[0].name
          }
        }
      }
    }
  }

  depends_on = [kubernetes_config_map.blackbox_exporter_config]
}

resource "kubernetes_service" "blackbox_exporter" {
  metadata {
    # Name must match the address used in scrape relabeling:
    #   replacement = "prometheus-prometheus-blackbox-exporter:9115"
    name      = "prometheus-prometheus-blackbox-exporter"
    namespace = var.namespace
    labels = {
      app = "blackbox-exporter"
    }
  }

  spec {
    selector = {
      app = "blackbox-exporter"
    }

    port {
      name        = "http"
      port        = 9115
      target_port = 9115
    }

    type = "ClusterIP"
  }
}

# ─── Speedtest exporter on Raspberry Pi (WiFi sample point) ─────────────────

resource "kubernetes_deployment" "speedtest_exporter" {
  metadata {
    name      = "speedtest-exporter"
    namespace = var.namespace
    labels    = { app = "speedtest-exporter" }
  }

  spec {
    replicas = 1

    selector {
      match_labels = { app = "speedtest-exporter" }
    }

    template {
      metadata {
        labels = { app = "speedtest-exporter" }
      }

      spec {
        container {
          name  = "speedtest-exporter"
          image = "ghcr.io/miguelndecarvalho/speedtest-exporter:v3.5.4"

          port {
            container_port = 9798
          }

          # A speedtest run buffers ~200MB of download, so a 128Mi limit got the
          # container OOMKilled (exit 137) mid-test — it crash-looped 8000+ times
          # and never reported a result. 320Mi covers a run with headroom.
          resources {
            requests = { cpu = "50m", memory = "96Mi" }
            limits   = { cpu = "500m", memory = "320Mi" }
          }

          # Probe the landing page, NOT /healthz (this image has no such route —
          # it returned 404, so the kubelet SIGKILLed the container ~every 2 min:
          # 627 restarts, exit 137 misread as OOM). Root "/" returns 200 instantly;
          # do NOT use "/metrics" — that path runs a real speedtest on every hit.
          liveness_probe {
            http_get {
              path = "/"
              port = 9798
            }
            initial_delay_seconds = 10
            period_seconds        = 30
            timeout_seconds       = 5
          }
        }
      }
    }
  }
}

resource "kubernetes_service" "speedtest_exporter" {
  metadata {
    name      = "speedtest-exporter"
    namespace = var.namespace
    labels    = { app = "speedtest-exporter" }
  }

  spec {
    selector = { app = "speedtest-exporter" }

    port {
      name        = "metrics"
      port        = 9799
      target_port = 9798
      node_port   = 30099
    }

    type = "NodePort"
  }
}