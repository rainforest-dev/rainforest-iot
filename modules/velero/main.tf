resource "kubernetes_namespace" "velero" {
  metadata {
    name = var.namespace
  }
}

# Velero needs the S3 credentials stored as a Kubernetes Secret
resource "kubernetes_secret" "velero_credentials" {
  metadata {
    name      = "velero-s3-credentials"
    namespace = kubernetes_namespace.velero.metadata[0].name
  }

  data = {
    "cloud" = <<-EOT
      [default]
      aws_access_key_id = ${var.s3_access_key}
      aws_secret_access_key = ${var.s3_secret_key}
    EOT
  }

  type = "Opaque"
}

resource "helm_release" "velero" {
  name       = "velero"
  repository = "https://vmware-tanzu.github.io/helm-charts"
  chart      = "velero"
  version    = var.chart_version
  namespace  = kubernetes_namespace.velero.metadata[0].name

  values = [
    yamlencode({
      credentials = {
        useSecret = false
      }

      initContainers = [
        {
          name  = "velero-plugin-for-aws"
          image = "velero/velero-plugin-for-aws:v1.14.1"
          volumeMounts = [
            { mountPath = "/target", name = "plugins" }
          ]
        }
      ]

      configuration = {
        backupStorageLocation = [
          {
            name     = "default"
            provider = "aws"
            bucket   = var.s3_bucket
            config = {
              # Garage rejects any region but its own. No checksumAlgorithm override is
              # needed: tested 2026-12-04 with Velero 1.18 and this plugin version.
              region           = var.s3_region
              s3ForcePathStyle = "true"
              s3Url            = var.s3_endpoint
              publicUrl        = var.s3_endpoint
            }
            credential = {
              name = kubernetes_secret.velero_credentials.metadata[0].name
              key  = "cloud"
            }
          }
        ]

        volumeSnapshotLocation = [
          {
            name     = "default"
            provider = "aws"
            config = {
              region = var.s3_region
            }
          }
        ]
      }

      resources = {
        requests = { cpu = "50m", memory = "64Mi" }
        limits   = { cpu = "500m", memory = "256Mi" }
      }

      nodeAgent = {
        enabled       = true
        podVolumePath = "/var/lib/kubelet/pods"
        resources = {
          requests = { cpu = "25m", memory = "32Mi" }
          limits   = { cpu = "250m", memory = "128Mi" }
        }
      }

      schedules = {
        daily-full-backup = {
          disabled                   = false
          schedule                   = var.backup_schedule
          useOwnerReferencesInBackup = false
          template = {
            ttl                     = var.backup_ttl
            includedNamespaces      = ["*"]
            storageLocation         = "default"
            volumeSnapshotLocations = ["default"]
          }
        }
      }
    })
  ]

  depends_on = [kubernetes_secret.velero_credentials]
}
