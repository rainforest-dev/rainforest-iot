# Nightly consistent copy of Grafana's SQLite database onto the Pi's disk.
#
# Grafana keeps users, service-account tokens, annotations, alert state and any dashboard edited
# in the UI in grafana.db on its local-path PVC. Velero backs up Kubernetes objects only, not PVC
# files, so this job copies the database with SQLite's backup API (never the live file) into
# grafana_backup_host_dir. docker-volume-backup (modules/docker-volume-backup) mounts that
# directory and takes it to MinIO with the Pi's Docker volumes 15 minutes later.
#
# Prometheus and Loki are not copied: both keep 7 days, and a daily copy of 10 GiB each would
# grow every later hop (T7, the NAS's Synology Drive copy, Google Drive) for data that is
# already a week old when restored.
#
# Run it now: kubectl -n <namespace> create job --from=cronjob/grafana-db-snapshot grafana-db-snapshot-manual
resource "kubernetes_cron_job_v1" "grafana_db_snapshot" {
  count = var.grafana_backup_host_dir == "" ? 0 : 1

  metadata {
    name      = "grafana-db-snapshot"
    namespace = var.namespace
  }

  spec {
    # UTC, like docker-volume-backup's cron (03:00 UTC = 11:00 Taipei).
    schedule                      = var.grafana_backup_schedule
    timezone                      = "Etc/UTC"
    concurrency_policy            = "Forbid"
    successful_jobs_history_limit = 1
    failed_jobs_history_limit     = 2

    job_template {
      metadata {}

      spec {
        backoff_limit = 2

        template {
          metadata {
            labels = {
              app = "grafana-db-snapshot"
            }
          }

          spec {
            restart_policy = "OnFailure"

            container {
              name  = "snapshot"
              image = "python:3.13-alpine"
              command = ["python3", "-c", <<-PY
                import os, sqlite3
                src = sqlite3.connect("file:/grafana/grafana.db?mode=ro", uri=True)
                dst = sqlite3.connect("/out/grafana.db.tmp")
                src.backup(dst)
                ok = dst.execute("PRAGMA integrity_check").fetchone()[0]
                dst.close()
                src.close()
                if ok != "ok":
                    raise SystemExit("integrity_check: " + ok)
                os.chmod("/out/grafana.db.tmp", 0o600)
                os.replace("/out/grafana.db.tmp", "/out/grafana.db")
                print("grafana.db snapshot ok,", os.path.getsize("/out/grafana.db"), "bytes")
              PY
              ]

              resources {
                requests = {
                  cpu    = "10m"
                  memory = "32Mi"
                }
                limits = {
                  cpu    = "200m"
                  memory = "128Mi"
                }
              }

              volume_mount {
                name       = "grafana"
                mount_path = "/grafana"
                read_only  = true
              }

              volume_mount {
                name       = "out"
                mount_path = "/out"
              }
            }

            volume {
              name = "grafana"
              persistent_volume_claim {
                # kube-prometheus-stack names Grafana's PVC <release>-grafana.
                claim_name = "${helm_release.prometheus_stack.name}-grafana"
                read_only  = true
              }
            }

            volume {
              name = "out"
              host_path {
                path = var.grafana_backup_host_dir
                type = "DirectoryOrCreate"
              }
            }
          }
        }
      }
    }
  }
}
