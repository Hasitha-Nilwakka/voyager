variable "organization_id" {
  description = "Numeric GCP organization ID."
  type        = string
}

variable "billing_account_id" {
  description = "GCP billing account ID."
  type        = string
}

variable "shared_project_id" {
  type = string
}

variable "test_project_id" {
  type = string
}

variable "prod_project_id" {
  type = string
}

variable "state_bucket_name" {
  description = "Globally unique Terraform state bucket name."
  type        = string
}

variable "region" {
  type    = string
  default = "europe-north1"
}

variable "monthly_budgets_eur" {
  description = "Monthly budgets keyed by shared, test, and prod."
  type        = map(number)
  default = {
    shared = 25
    test   = 150
    prod   = 400
  }
}

variable "billing_alert_email" {
  description = "Reachable email address for Cloud Billing budget alerts."
  type        = string
  sensitive   = true

  validation {
    condition = (
      can(regex("^[^@]+@[^@]+\\.[^@]+$", var.billing_alert_email)) &&
      !startswith(var.billing_alert_email, "REPLACE_")
    )
    error_message = "billing_alert_email must be a real email inbox you can access."
  }
}

variable "billing_notification_channels" {
  description = "Additional Monitoring email notification channel resource names."
  type        = list(string)
  default     = []
}
