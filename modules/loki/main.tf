terraform {
  required_providers {
    helm = {
      source                = "hashicorp/helm"
      version               = "~> 2.12"
      configuration_aliases = [helm]
    }
  }
}

# Loki 3 from Grafana's official `loki` chart in monolithic (SingleBinary) mode with
# filesystem storage, following the chart's single-binary example
# (production/helm/loki/single-binary-values.yaml) minus MinIO.
#
# This replaced the `loki-stack` chart (Loki 2.9.3 + Promtail) in 2026-12.
# Promtail reached end of life on 2026-03-02, and it was not shipping anything:
# Loki only had the `docker` and `k3s-pods` streams, both from Alloy. Alloy on the
# Pi (modules/grafana-alloy-pi) collects pod logs from /var/log/pods.
#
# The release name changed from "loki" to "loki-logs" on purpose. `name` forces a
# new release in the Helm provider, so Terraform uninstalls loki-stack first and
# only then installs this chart: the StatefulSet selector and NodePort 30100 cannot
# be shared, and an in-place `helm upgrade` across charts fails on both. Logs held
# by the old Loki (7-day retention) are not migrated; its PVC `storage-loki-0` is
# left behind and can be deleted once the new Loki is verified.
resource "helm_release" "loki" {
  name       = "loki-logs"
  repository = "https://grafana.github.io/helm-charts"
  chart      = "loki"
  version    = var.chart_version
  namespace  = var.namespace
  timeout    = 600 # Pi 5 needs extra time

  values = [
    yamlencode({
      deploymentMode = "SingleBinary"

      loki = {
        auth_enabled = false

        commonConfig = {
          replication_factor = 1
        }

        storage = {
          type = "filesystem"
        }

        schemaConfig = {
          configs = [
            {
              from         = "2024-04-01"
              store        = "tsdb"
              object_store = "filesystem"
              schema       = "v13"
              index = {
                prefix = "loki_index_"
                period = "24h"
              }
            }
          ]
        }

        limits_config = {
          reject_old_samples         = true
          reject_old_samples_max_age = "168h"
          retention_period           = var.retention
          # Alloy ships from the Pi, the mini and the Tainan NAS.
          ingestion_rate_mb       = 16
          ingestion_burst_size_mb = 32
          # Chart defaults kept from values.yaml; repeated because setting
          # limits_config replaces the whole map.
          max_cache_freshness_per_query = "10m"
          split_queries_by_interval     = "15m"
          query_timeout                 = "300s"
          volume_enabled                = true
        }

        compactor = {
          retention_enabled    = true
          delete_request_store = "filesystem"
        }

        querier = {
          max_concurrent = 2
        }
      }

      singleBinary = {
        replicas = 1
        resources = {
          requests = {
            cpu    = var.cpu_request
            memory = var.memory_request
          }
          limits = {
            cpu    = var.cpu_limit
            memory = var.memory_limit
          }
        }
        # Keep Go's heap a little under the container limit, as the chart's example does.
        extraEnv = [
          {
            name  = "GOMEMLIMIT"
            value = local.gomemlimit
          }
        ]
        persistence = {
          enabled      = true
          storageClass = var.storage_class
          size         = var.storage_size
          # The chart defaults to deleting the PVC with the StatefulSet; keep the logs
          # if the StatefulSet is ever deleted (for a resize or a release rename).
          enableStatefulSetAutoDeletePVC = false
        }
      }

      # The gateway is the chart's entry point for clients outside the cluster. Its
      # NodePort keeps the push URL that Alloy on the Pi, the mini and the NAS use:
      # http://<pi>:30100/loki/api/v1/push
      gateway = {
        enabled        = true
        verboseLogging = false
        # The chart sets no resources for the nginx gateway; cap it like every other container.
        resources = {
          requests = { cpu = "10m", memory = "32Mi" }
          limits   = { cpu = "100m", memory = "64Mi" }
        }
        service = {
          type     = "NodePort"
          nodePort = var.nodeport
        }
      }

      # Memcached caches default to several GiB; far too much for the Pi.
      chunksCache  = { enabled = false }
      resultsCache = { enabled = false }

      # No rules are loaded from ConfigMaps, so the rules sidecar has nothing to do.
      sidecar = { rules = { enabled = false } }

      # Test and canary pods are for chart CI and synthetic load.
      lokiCanary = { enabled = false }
      test       = { enabled = false }

      # Zero out the other deployment modes.
      backend        = { replicas = 0 }
      read           = { replicas = 0 }
      write          = { replicas = 0 }
      ingester       = { replicas = 0 }
      querier        = { replicas = 0 }
      queryFrontend  = { replicas = 0 }
      queryScheduler = { replicas = 0 }
      distributor    = { replicas = 0 }
      compactor      = { replicas = 0 }
      indexGateway   = { replicas = 0 }
      bloomPlanner   = { replicas = 0 }
      bloomBuilder   = { replicas = 0 }
      bloomGateway   = { replicas = 0 }
    })
  ]
}

moved {
  from = helm_release.loki_stack
  to   = helm_release.loki
}

locals {
  # Keep Go's heap under the container limit, so Loki collects garbage before the kernel kills it.
  memory_limit_mib = tonumber(regex("^([0-9]+)", var.memory_limit)[0]) * (endswith(var.memory_limit, "Gi") ? 1024 : 1)
  gomemlimit       = "${floor(local.memory_limit_mib * 0.85)}MiB"
}
