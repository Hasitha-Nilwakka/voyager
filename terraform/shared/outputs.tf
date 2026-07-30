output "registry" {
  value = "${google_artifact_registry_repository.images.location}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.images.repository_id}"
}

output "gitlab_ci_service_account" {
  value = google_service_account.gitlab_ci.email
}

output "gitlab_wif_provider" {
  value = google_iam_workload_identity_pool_provider.gitlab.name
}

output "gitlab_wif_audience" {
  value = var.gitlab_oidc_audience
}
