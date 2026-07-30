variable "project_id" {
  type = string
}

variable "region" {
  type    = string
  default = "europe-north1"
}

variable "environment_node_service_accounts" {
  description = "GKE node service-account emails for test and prod."
  type        = set(string)
}

variable "gitlab_project_path" {
  description = "Full GitLab namespace/project path trusted by Workload Identity Federation."
  type        = string
}

variable "gitlab_namespace_path" {
  description = "Top-level GitLab namespace trusted by Workload Identity Federation."
  type        = string
}

variable "gitlab_oidc_audience" {
  description = "Audience requested by GitLab CI ID tokens."
  type        = string
  default     = "https://gitlab.com"
}
