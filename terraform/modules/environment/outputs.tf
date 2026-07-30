output "cluster" {
  value = {
    name           = module.gke.name
    location       = module.gke.location
    endpoint       = module.gke.endpoint
    endpoint_dns   = module.gke.endpoint_dns
    ca_certificate = module.gke.ca_certificate
  }
  sensitive = true
}

output "node_service_account" {
  value = google_service_account.gke_nodes.email
}

output "database_private_dns" {
  value = google_dns_record_set.database.name
}

output "public_dns_name_servers" {
  value = google_dns_managed_zone.public.name_servers
}

output "certificate_map_name" {
  value = google_certificate_manager_certificate_map.public.name
}

output "log_bucket" {
  value = google_storage_bucket.logs.name
}

output "workload_service_accounts" {
  value = {
    for key, account in google_service_account.workload : key => account.email
  }
}

output "private_ca_pool" {
  value = google_privateca_ca_pool.private.id
}
