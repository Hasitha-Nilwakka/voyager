variable "project_id" {
  type = string
}

variable "environment" {
  type = string
  validation {
    condition     = contains(["test", "prod"], var.environment)
    error_message = "environment must be test or prod."
  }
}

variable "production" {
  type = bool
}

variable "region" {
  type = string
}

variable "zones" {
  type = list(string)
}

variable "domain" {
  description = "Registered root domain without a trailing dot."
  type        = string
}

variable "database_tier" {
  type = string
}

variable "node_machine_types" {
  type = object({
    main       = string
    tools      = string
    monitoring = string
  })
}

variable "node_max_count" {
  type    = number
  default = 3
}

variable "deletion_protection" {
  description = "Protect long-lived resources from Terraform deletion. Keep false for this short-lived review environment."
  type        = bool
  default     = false
}

variable "authorized_admin_cidrs" {
  description = "Private/VPN CIDRs allowed to reach administrative resources."
  type        = list(string)
  default     = ["10.0.0.0/8"]
}

variable "public_dns_delegations" {
  description = "Child public zone FQDNs and their authoritative name servers."
  type        = map(list(string))
  default     = {}
}

variable "alertmanager_receiver_url" {
  description = "Optional receiver URL. Prefer creating the version out-of-band."
  type        = string
  sensitive   = true
  default     = null
}
