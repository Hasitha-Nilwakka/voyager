provider "google" {
  project = var.project_id
  region  = var.region
}

resource "google_project_service" "shared" {
  for_each = toset([
    "artifactregistry.googleapis.com",
    "iam.googleapis.com",
    "iamcredentials.googleapis.com",
    "sts.googleapis.com",
  ])

  project            = var.project_id
  service            = each.value
  disable_on_destroy = false
}

resource "google_artifact_registry_repository" "images" {
  location               = var.region
  project                = var.project_id
  repository_id          = "voyager-images"
  description            = "Private Voyager frontend and backend images"
  format                 = "DOCKER"
  cleanup_policy_dry_run = false

  cleanup_policies {
    id     = "delete-untagged"
    action = "DELETE"
    condition {
      tag_state  = "UNTAGGED"
      older_than = "604800s"
    }
  }

  cleanup_policies {
    id     = "keep-recent"
    action = "KEEP"
    most_recent_versions {
      keep_count = 20
    }
  }

  depends_on = [google_project_service.shared]
}

resource "google_artifact_registry_repository_iam_member" "node_reader" {
  for_each = var.environment_node_service_accounts

  project    = var.project_id
  location   = google_artifact_registry_repository.images.location
  repository = google_artifact_registry_repository.images.name
  role       = "roles/artifactregistry.reader"
  member     = "serviceAccount:${each.value}"
}

resource "google_service_account" "gitlab_ci" {
  project      = var.project_id
  account_id   = "voyager-gitlab-ci"
  display_name = "Voyager GitLab CI"
}

resource "google_artifact_registry_repository_iam_member" "gitlab_writer" {
  project    = var.project_id
  location   = google_artifact_registry_repository.images.location
  repository = google_artifact_registry_repository.images.name
  role       = "roles/artifactregistry.writer"
  member     = "serviceAccount:${google_service_account.gitlab_ci.email}"
}

resource "google_iam_workload_identity_pool" "gitlab" {
  project                   = var.project_id
  workload_identity_pool_id = "voyager-gitlab"
  display_name              = "Voyager GitLab"
  description               = "Keyless identity pool for the Voyager GitLab pipeline"

  depends_on = [google_project_service.shared]
}

resource "google_iam_workload_identity_pool_provider" "gitlab" {
  project                            = var.project_id
  workload_identity_pool_id          = google_iam_workload_identity_pool.gitlab.workload_identity_pool_id
  workload_identity_pool_provider_id = "gitlab"
  display_name                       = "GitLab.com"
  description                        = "Trust GitLab OIDC tokens for the Voyager main branch"

  attribute_mapping = {
    "google.subject"         = "assertion.sub"
    "attribute.project_path" = "assertion.project_path"
    "attribute.ref_path"     = "assertion.ref_path"
  }

  attribute_condition = <<-EOT
    assertion.project_path == "${var.gitlab_project_path}" &&
    assertion.namespace_path == "${var.gitlab_namespace_path}" &&
    assertion.ref_path == "refs/heads/main"
  EOT

  oidc {
    issuer_uri        = "https://gitlab.com/"
    allowed_audiences = [var.gitlab_oidc_audience]
  }
}

resource "google_service_account_iam_member" "gitlab_ci_workload_identity" {
  service_account_id = google_service_account.gitlab_ci.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.googleapis.com/${google_iam_workload_identity_pool.gitlab.name}/attribute.project_path/${var.gitlab_project_path}"
}
