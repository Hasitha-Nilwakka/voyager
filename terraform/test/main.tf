provider "google" {
  project = var.project_id
  region  = var.region
}

data "google_client_config" "current" {}

module "environment" {
  source = "../modules/environment"

  project_id             = var.project_id
  environment            = "test"
  production             = false
  region                 = var.region
  zones                  = var.zones
  domain                 = var.domain
  database_tier          = "db-custom-1-3840"
  authorized_admin_cidrs = var.authorized_admin_cidrs
  node_max_count         = 2
  node_machine_types = {
    main       = "e2-medium"
    tools      = "e2-standard-2"
    monitoring = "e2-standard-2"
  }
}

provider "kubernetes" {
  host  = "https://${module.environment.cluster.endpoint_dns}"
  token = data.google_client_config.current.access_token
}

provider "helm" {
  kubernetes = {
    host  = "https://${module.environment.cluster.endpoint_dns}"
    token = data.google_client_config.current.access_token
  }
}

resource "helm_release" "argocd" {
  name             = "argocd"
  namespace        = "argocd"
  create_namespace = true
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = var.argocd_chart_version
  atomic           = true
  timeout          = 900

  values = [yamlencode({
    global = {
      nodeSelector = {
        workload = "tools"
      }
      tolerations = [{
        key      = "workload"
        operator = "Equal"
        value    = "tools"
        effect   = "NoSchedule"
      }]
    }
    server = {
      service = {
        type = "ClusterIP"
        annotations = {
          "cloud.google.com/neg" = "{\"ingress\": true}"
        }
      }
      ingress = {
        enabled          = true
        controller       = "gke"
        ingressClassName = "gce"
        hostname         = "argocd.test-public.hasitha-voyager.website"
        annotations = {
          "external-dns.alpha.kubernetes.io/hostname" = "argocd.test-public.hasitha-voyager.website"
          "networking.gke.io/certmap"                 = "voyager-test-public"
        }
        gke = {
          backendConfig = {
            healthCheck = {
              checkIntervalSec   = 30
              timeoutSec         = 5
              healthyThreshold   = 1
              unhealthyThreshold = 2
              type               = "HTTP"
              requestPath        = "/healthz"
              port               = 8080
            }
          }
          frontendConfig = {
            redirectToHttps = {
              enabled = true
            }
          }
          managedCertificate = {
            create = false
          }
        }
      }
    }
    configs = {
      params = {
        "server.insecure" = true
      }
      cm = {
        "application.resourceTrackingMethod" = "annotation"
        "accounts.gitlab-ci"                 = "apiKey"
      }
      rbac = {
        "policy.default" = "role:readonly"
        "policy.csv"     = <<-EOT
          p, role:gitlab-ci, applications, get, voyager-test/*, allow
          p, role:gitlab-ci, applications, sync, voyager-test/*, allow
          p, role:gitlab-ci, applications, action/*, voyager-test/*, allow
          g, gitlab-ci, role:gitlab-ci
        EOT
      }
    }
  })]

  depends_on = [module.environment]
}
