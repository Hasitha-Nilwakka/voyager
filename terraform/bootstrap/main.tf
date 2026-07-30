provider "google" {
  region = var.region
}

provider "google" {
  alias                 = "billing_budgets"
  region                = var.region
  billing_project       = var.shared_project_id
  user_project_override = true
}

locals {
  projects = {
    shared = var.shared_project_id
    test   = var.test_project_id
    prod   = var.prod_project_id
  }
}

resource "google_project" "environment" {
  for_each = local.projects

  name                = "voyager-${each.key}"
  project_id          = each.value
  org_id              = var.organization_id
  billing_account     = var.billing_account_id
  auto_create_network = false

  labels = {
    application = "voyager"
    environment = each.key
    managed_by  = "terraform"
  }
}

resource "google_project_service" "bootstrap" {
  for_each = toset([
    "billingbudgets.googleapis.com",
    "cloudbilling.googleapis.com",
    "monitoring.googleapis.com",
    "storage.googleapis.com",
  ])

  project            = google_project.environment["shared"].project_id
  service            = each.value
  disable_on_destroy = false
}

resource "google_storage_bucket" "terraform_state" {
  name                        = var.state_bucket_name
  project                     = google_project.environment["shared"].project_id
  location                    = var.region
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = false

  versioning {
    enabled = true
  }

  lifecycle_rule {
    condition {
      num_newer_versions = 20
      with_state         = "ARCHIVED"
    }
    action {
      type = "Delete"
    }
  }

  depends_on = [google_project_service.bootstrap]
}

resource "google_monitoring_notification_channel" "billing_email" {
  project      = google_project.environment["shared"].project_id
  display_name = "Voyager billing alerts"
  type         = "email"

  labels = {
    email_address = var.billing_alert_email
  }

  depends_on = [google_project_service.bootstrap]
}

resource "google_billing_budget" "project" {
  for_each = local.projects

  provider        = google.billing_budgets
  billing_account = var.billing_account_id
  display_name    = "Voyager ${each.key} monthly budget"

  budget_filter {
    projects = ["projects/${google_project.environment[each.key].number}"]
  }

  amount {
    specified_amount {
      currency_code = "EUR"
      units         = tostring(var.monthly_budgets_eur[each.key])
    }
  }

  dynamic "threshold_rules" {
    for_each = toset([0.25, 0.50, 0.75, 1.00])
    content {
      threshold_percent = threshold_rules.value
      spend_basis       = "CURRENT_SPEND"
    }
  }

  all_updates_rule {
    monitoring_notification_channels = concat(
      [google_monitoring_notification_channel.billing_email.name],
      var.billing_notification_channels,
    )
    disable_default_iam_recipients = false
  }

  depends_on = [
    google_monitoring_notification_channel.billing_email,
    google_project_service.bootstrap,
  ]
}
