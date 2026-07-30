variable "project_id" {
  type = string
}

variable "domain" {
  type = string
}

variable "region" {
  type    = string
  default = "europe-north1"
}

variable "zones" {
  type    = list(string)
  default = ["europe-north1-a", "europe-north1-b", "europe-north1-c"]
}

variable "authorized_admin_cidrs" {
  type = list(string)
}

variable "public_dns_delegations" {
  type    = map(list(string))
  default = {}
}

variable "argocd_chart_version" {
  type    = string
  default = "10.2.1"
}
