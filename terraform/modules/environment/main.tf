locals {
  name              = "voyager-${var.environment}"
  network_name      = "${local.name}-vpc"
  public_dns_name   = var.production ? "${var.domain}." : "${var.environment}-public.${var.domain}."
  private_dns_name  = "${var.environment}-private.${var.domain}."
  public_hostnames  = var.production ? [var.domain, "*.${var.domain}"] : ["*.${var.environment}-public.${var.domain}"]
  gke_workload_pool = "${var.project_id}.svc.id.goog"

  labels = {
    application = "voyager"
    environment = var.environment
    managed_by  = "terraform"
  }

  workload_identities = {
    external-dns = {
      namespace = "external-dns"
      ksa       = "external-dns"
    }
    external-secrets = {
      namespace = "external-secrets"
      ksa       = "external-secrets"
    }
    loki = {
      namespace = "loki"
      ksa       = "loki"
    }
    grafana = {
      namespace = "monitoring"
      ksa       = "kube-prometheus-stack-grafana"
    }
    cas-issuer = {
      namespace = "cert-manager"
      ksa       = "google-cas-issuer"
    }
  }
}

resource "google_project_service" "environment" {
  for_each = toset([
    "artifactregistry.googleapis.com",
    "certificatemanager.googleapis.com",
    "compute.googleapis.com",
    "container.googleapis.com",
    "dns.googleapis.com",
    "iamcredentials.googleapis.com",
    "logging.googleapis.com",
    "monitoring.googleapis.com",
    "privateca.googleapis.com",
    "secretmanager.googleapis.com",
    "servicenetworking.googleapis.com",
    "sqladmin.googleapis.com",
    "storage.googleapis.com",
  ])

  project            = var.project_id
  service            = each.value
  disable_on_destroy = false
}

resource "time_sleep" "api_propagation" {
  create_duration = "180s"

  depends_on = [google_project_service.environment]
}

module "network" {
  source  = "terraform-google-modules/network/google"
  version = "18.1.2"

  project_id   = var.project_id
  network_name = local.network_name
  routing_mode = "REGIONAL"

  subnets = [
    {
      subnet_name           = "${local.name}-gke"
      subnet_ip             = var.production ? "10.20.0.0/20" : "10.10.0.0/20"
      subnet_region         = var.region
      subnet_private_access = true
      description           = "Private GKE nodes and internal load balancers"
    }
  ]

  secondary_ranges = {
    "${local.name}-gke" = [
      {
        range_name    = "${local.name}-pods"
        ip_cidr_range = var.production ? "10.24.0.0/14" : "10.12.0.0/14"
      },
      {
        range_name    = "${local.name}-services"
        ip_cidr_range = var.production ? "10.28.0.0/20" : "10.18.0.0/20"
      }
    ]
  }

  depends_on = [time_sleep.api_propagation]
}

resource "google_compute_router" "main" {
  name    = "${local.name}-router"
  project = var.project_id
  region  = var.region
  network = module.network.network_id
}

resource "google_compute_router_nat" "main" {
  name                               = "${local.name}-nat"
  project                            = var.project_id
  region                             = var.region
  router                             = google_compute_router.main.name
  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "LIST_OF_SUBNETWORKS"
  min_ports_per_vm                   = 64

  subnetwork {
    name                    = module.network.subnets_ids[0]
    source_ip_ranges_to_nat = ["ALL_IP_RANGES"]
  }

  log_config {
    enable = true
    filter = "ERRORS_ONLY"
  }
}

resource "google_compute_global_address" "private_services" {
  name          = "${local.name}-private-services"
  project       = var.project_id
  purpose       = "VPC_PEERING"
  address_type  = "INTERNAL"
  prefix_length = 16
  network       = module.network.network_id
}

resource "google_service_networking_connection" "private_services" {
  network                 = module.network.network_id
  service                 = "servicenetworking.googleapis.com"
  reserved_peering_ranges = [google_compute_global_address.private_services.name]
}

resource "google_compute_firewall" "admin_private_ingress" {
  name      = "${local.name}-allow-admin-private"
  project   = var.project_id
  network   = module.network.network_name
  direction = "INGRESS"
  priority  = 900

  source_ranges = var.authorized_admin_cidrs
  target_tags   = ["voyager-admin"]

  allow {
    protocol = "tcp"
    ports    = ["22", "443"]
  }

  log_config {
    metadata = "INCLUDE_ALL_METADATA"
  }
}

resource "google_service_account" "gke_nodes" {
  project      = var.project_id
  account_id   = "voyager-gke-nodes"
  display_name = "Voyager GKE nodes"
}

resource "google_project_iam_member" "gke_node_roles" {
  for_each = toset([
    "roles/container.defaultNodeServiceAccount",
    "roles/logging.logWriter",
    "roles/monitoring.metricWriter",
    "roles/monitoring.viewer",
    "roles/stackdriver.resourceMetadata.writer",
  ])

  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.gke_nodes.email}"
}

module "gke" {
  source  = "terraform-google-modules/kubernetes-engine/google//modules/private-cluster"
  version = "44.3.0"

  project_id = var.project_id
  name       = "${local.name}-gke"
  region     = var.region
  regional   = var.production
  zones      = var.zones

  network           = module.network.network_name
  subnetwork        = "${local.name}-gke"
  ip_range_pods     = "${local.name}-pods"
  ip_range_services = "${local.name}-services"

  create_service_account   = false
  service_account          = google_service_account.gke_nodes.email
  remove_default_node_pool = true

  enable_private_nodes          = true
  enable_private_endpoint       = true
  dns_allow_external_traffic    = true
  dns_enable_k8s_tokens_via_dns = true
  master_ipv4_cidr_block        = var.production ? "172.16.1.0/28" : "172.16.0.0/28"
  master_authorized_networks = [
    for cidr in var.authorized_admin_cidrs : {
      cidr_block   = cidr
      display_name = "approved-admin-network"
    }
  ]

  identity_namespace                 = local.gke_workload_pool
  enable_shielded_nodes              = true
  enable_binary_authorization        = true
  network_policy                     = false
  datapath_provider                  = "ADVANCED_DATAPATH"
  horizontal_pod_autoscaling         = true
  enable_vertical_pod_autoscaling    = true
  enable_cost_allocation             = true
  enable_resource_consumption_export = true
  dns_cache                          = true
  add_master_webhook_firewall_rules  = true
  firewall_inbound_ports             = ["9443", "10250"]
  deletion_protection                = var.deletion_protection
  release_channel                    = "REGULAR"

  node_pools = [
    {
      name               = "main"
      machine_type       = var.node_machine_types.main
      node_locations     = join(",", var.zones)
      min_count          = 1
      max_count          = var.node_max_count
      initial_node_count = 1
      disk_size_gb       = 30
      disk_type          = "pd-standard"
      image_type         = "COS_CONTAINERD"
      auto_repair        = true
      auto_upgrade       = true
      service_account    = google_service_account.gke_nodes.email
      spot               = !var.production
      enable_secure_boot = true
    },
    {
      name               = "tools"
      machine_type       = var.node_machine_types.tools
      node_locations     = join(",", var.zones)
      min_count          = 1
      max_count          = var.node_max_count
      initial_node_count = 1
      disk_size_gb       = 30
      disk_type          = "pd-standard"
      image_type         = "COS_CONTAINERD"
      auto_repair        = true
      auto_upgrade       = true
      service_account    = google_service_account.gke_nodes.email
      spot               = !var.production
      enable_secure_boot = true
    },
    {
      name               = "monitoring"
      machine_type       = var.node_machine_types.monitoring
      node_locations     = join(",", var.zones)
      min_count          = 1
      max_count          = var.node_max_count
      initial_node_count = 1
      disk_size_gb       = 30
      disk_type          = "pd-standard"
      image_type         = "COS_CONTAINERD"
      auto_repair        = true
      auto_upgrade       = true
      service_account    = google_service_account.gke_nodes.email
      spot               = !var.production
      enable_secure_boot = true
    }
  ]

  node_pools_labels = {
    all = local.labels
    main = {
      workload = "main"
    }
    tools = {
      workload = "tools"
    }
    monitoring = {
      workload = "monitoring"
    }
  }

  node_pools_taints = {
    all  = []
    main = []
    tools = [
      {
        key    = "workload"
        value  = "tools"
        effect = "NO_SCHEDULE"
      }
    ]
    monitoring = [
      {
        key    = "workload"
        value  = "monitoring"
        effect = "NO_SCHEDULE"
      }
    ]
  }

  depends_on = [
    google_compute_router_nat.main,
    google_project_iam_member.gke_node_roles,
  ]
}

resource "random_password" "database" {
  length  = 32
  special = true
}

resource "random_password" "jwt" {
  length  = 64
  special = false
}

resource "random_password" "grafana" {
  length  = 32
  special = true
}

resource "google_sql_database_instance" "postgres" {
  name             = "${local.name}-postgres"
  project          = var.project_id
  region           = var.region
  database_version = "POSTGRES_17"

  settings {
    tier              = var.database_tier
    edition           = "ENTERPRISE"
    availability_type = var.production ? "REGIONAL" : "ZONAL"
    disk_type         = "PD_SSD"
    disk_size         = var.production ? 50 : 20
    disk_autoresize   = true

    ip_configuration {
      ipv4_enabled                                  = false
      private_network                               = module.network.network_id
      enable_private_path_for_google_cloud_services = true
      ssl_mode                                      = "ENCRYPTED_ONLY"
    }

    backup_configuration {
      enabled                        = true
      point_in_time_recovery_enabled = true
      start_time                     = "02:00"
      transaction_log_retention_days = var.production ? 7 : 1

      backup_retention_settings {
        retained_backups = var.production ? 30 : 7
        retention_unit   = "COUNT"
      }
    }

    database_flags {
      name  = "log_connections"
      value = "on"
    }

    maintenance_window {
      day          = 7
      hour         = 3
      update_track = "stable"
    }

    insights_config {
      query_insights_enabled  = true
      record_application_tags = true
      record_client_address   = false
    }

    user_labels = local.labels
  }

  deletion_protection = var.deletion_protection

  depends_on = [
    time_sleep.api_propagation,
    google_service_networking_connection.private_services,
  ]
}

resource "google_sql_database" "application" {
  project  = var.project_id
  instance = google_sql_database_instance.postgres.name
  name     = "voyager"
}

resource "google_sql_user" "application" {
  project  = var.project_id
  instance = google_sql_database_instance.postgres.name
  name     = "voyager"
  password = random_password.database.result
}

resource "google_secret_manager_secret" "database" {
  project   = var.project_id
  secret_id = "voyager-database"

  replication {
    user_managed {
      replicas {
        location = var.region
      }
    }
  }

  labels = local.labels

  depends_on = [time_sleep.api_propagation]
}

resource "google_secret_manager_secret_version" "database" {
  secret = google_secret_manager_secret.database.id
  secret_data = jsonencode({
    POSTGRES_SERVER_HOST = google_sql_database_instance.postgres.private_ip_address
    POSTGRES_USER        = google_sql_user.application.name
    POSTGRES_PASSWORD    = random_password.database.result
    POSTGRES_DB          = google_sql_database.application.name
    JWT_KEY              = random_password.jwt.result
  })
}

resource "google_secret_manager_secret" "alertmanager" {
  project   = var.project_id
  secret_id = "voyager-alertmanager"

  replication {
    user_managed {
      replicas {
        location = var.region
      }
    }
  }

  labels = local.labels

  depends_on = [time_sleep.api_propagation]
}

resource "google_secret_manager_secret_version" "alertmanager" {
  count = var.alertmanager_receiver_url == null ? 0 : 1

  secret      = google_secret_manager_secret.alertmanager.id
  secret_data = var.alertmanager_receiver_url
}

resource "google_secret_manager_secret" "grafana" {
  project   = var.project_id
  secret_id = "voyager-grafana"

  replication {
    user_managed {
      replicas {
        location = var.region
      }
    }
  }

  labels = local.labels

  depends_on = [time_sleep.api_propagation]
}

resource "google_secret_manager_secret_version" "grafana" {
  secret      = google_secret_manager_secret.grafana.id
  secret_data = random_password.grafana.result
}

resource "google_storage_bucket" "logs" {
  name                        = "${var.project_id}-voyager-logs"
  project                     = var.project_id
  location                    = var.region
  storage_class               = "STANDARD"
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = !var.deletion_protection

  versioning {
    enabled = true
  }

  lifecycle_rule {
    condition {
      age = var.production ? 30 : 7
    }
    action {
      type = "Delete"
    }
  }

  lifecycle_rule {
    condition {
      age        = 1
      with_state = "ARCHIVED"
    }
    action {
      type = "Delete"
    }
  }

  labels = local.labels

  depends_on = [time_sleep.api_propagation]
}

resource "google_dns_managed_zone" "public" {
  name          = "${local.name}-public"
  project       = var.project_id
  dns_name      = local.public_dns_name
  description   = "Voyager ${var.environment} public DNS"
  force_destroy = !var.deletion_protection

  dnssec_config {
    state = "on"
  }

  labels = local.labels

  depends_on = [time_sleep.api_propagation]
}

resource "google_dns_managed_zone" "private" {
  name          = "${local.name}-private"
  project       = var.project_id
  dns_name      = local.private_dns_name
  description   = "Voyager ${var.environment} private DNS"
  visibility    = "private"
  force_destroy = !var.deletion_protection

  private_visibility_config {
    networks {
      network_url = module.network.network_id
    }
  }

  labels = local.labels
}

resource "google_dns_record_set" "public_delegation" {
  for_each = var.public_dns_delegations

  project      = var.project_id
  managed_zone = google_dns_managed_zone.public.name
  name         = each.key
  type         = "NS"
  ttl          = 300
  rrdatas      = each.value
}

resource "google_dns_record_set" "database" {
  project      = var.project_id
  managed_zone = google_dns_managed_zone.private.name
  name         = "db.${local.private_dns_name}"
  type         = "A"
  ttl          = 300
  rrdatas      = [google_sql_database_instance.postgres.private_ip_address]
}

resource "google_certificate_manager_dns_authorization" "public" {
  name     = "${local.name}-public"
  project  = var.project_id
  domain   = trimsuffix(local.public_dns_name, ".")
  location = "global"

  depends_on = [time_sleep.api_propagation]
}

resource "google_dns_record_set" "certificate_authorization" {
  project      = var.project_id
  managed_zone = google_dns_managed_zone.public.name
  name         = google_certificate_manager_dns_authorization.public.dns_resource_record[0].name
  type         = google_certificate_manager_dns_authorization.public.dns_resource_record[0].type
  ttl          = 300
  rrdatas      = [google_certificate_manager_dns_authorization.public.dns_resource_record[0].data]
}

resource "google_certificate_manager_certificate" "public" {
  name     = "${local.name}-public"
  project  = var.project_id
  location = "global"

  managed {
    domains            = local.public_hostnames
    dns_authorizations = [google_certificate_manager_dns_authorization.public.id]
  }

  labels = local.labels
}

resource "google_certificate_manager_certificate_map" "public" {
  name    = "${local.name}-public"
  project = var.project_id
  labels  = local.labels

  depends_on = [time_sleep.api_propagation]
}

resource "google_certificate_manager_certificate_map_entry" "public" {
  for_each = toset(local.public_hostnames)

  name         = "${local.name}-${substr(sha256(each.value), 0, 8)}"
  project      = var.project_id
  map          = google_certificate_manager_certificate_map.public.name
  certificates = [google_certificate_manager_certificate.public.id]
  hostname     = each.value
}

resource "google_privateca_ca_pool" "private" {
  name     = "${local.name}-private"
  project  = var.project_id
  location = var.region
  tier     = "DEVOPS"

  publishing_options {
    publish_ca_cert = true
    publish_crl     = false
  }

  labels = local.labels

  depends_on = [time_sleep.api_propagation]
}

resource "google_privateca_certificate_authority" "private" {
  certificate_authority_id               = "${local.name}-private"
  project                                = var.project_id
  location                               = var.region
  pool                                   = google_privateca_ca_pool.private.name
  type                                   = "SELF_SIGNED"
  lifetime                               = "315360000s"
  deletion_protection                    = var.deletion_protection
  skip_grace_period                      = !var.deletion_protection
  ignore_active_certificates_on_deletion = !var.deletion_protection

  key_spec {
    algorithm = "EC_P256_SHA256"
  }

  config {
    subject_config {
      subject {
        organization = "Voyager"
        common_name  = "${local.name} private CA"
      }
    }

    x509_config {
      ca_options {
        is_ca = true
      }
      key_usage {
        base_key_usage {
          cert_sign = true
          crl_sign  = true
        }
        extended_key_usage {}
      }
    }
  }
}

resource "google_service_account" "workload" {
  for_each = local.workload_identities

  project      = var.project_id
  account_id   = "voyager-${each.key}"
  display_name = "Voyager ${each.key}"
}

resource "google_service_account_iam_member" "workload_identity" {
  for_each = local.workload_identities

  service_account_id = google_service_account.workload[each.key].name
  role               = "roles/iam.workloadIdentityUser"
  member             = "serviceAccount:${local.gke_workload_pool}[${each.value.namespace}/${each.value.ksa}]"

  depends_on = [module.gke]
}

resource "google_project_iam_member" "external_dns" {
  project = var.project_id
  role    = "roles/dns.admin"
  member  = "serviceAccount:${google_service_account.workload["external-dns"].email}"
}

resource "google_secret_manager_secret_iam_member" "external_secrets_database" {
  project   = var.project_id
  secret_id = google_secret_manager_secret.database.secret_id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.workload["external-secrets"].email}"
}

resource "google_secret_manager_secret_iam_member" "external_secrets_alertmanager" {
  project   = var.project_id
  secret_id = google_secret_manager_secret.alertmanager.secret_id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.workload["external-secrets"].email}"
}

resource "google_secret_manager_secret_iam_member" "external_secrets_grafana" {
  project   = var.project_id
  secret_id = google_secret_manager_secret.grafana.secret_id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.workload["external-secrets"].email}"
}

resource "google_storage_bucket_iam_member" "loki" {
  bucket = google_storage_bucket.logs.name
  role   = "roles/storage.objectAdmin"
  member = "serviceAccount:${google_service_account.workload["loki"].email}"
}

resource "google_project_iam_member" "grafana" {
  project = var.project_id
  role    = "roles/monitoring.viewer"
  member  = "serviceAccount:${google_service_account.workload["grafana"].email}"
}

resource "google_privateca_ca_pool_iam_member" "cas_issuer" {
  ca_pool  = google_privateca_ca_pool.private.id
  role     = "roles/privateca.certificateRequester"
  member   = "serviceAccount:${google_service_account.workload["cas-issuer"].email}"
  location = var.region
  project  = var.project_id
}
