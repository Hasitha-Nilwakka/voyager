output "cluster_name" {
  value = nonsensitive(module.environment.cluster.name)
}

output "cluster_location" {
  value = nonsensitive(module.environment.cluster.location)
}

output "public_dns_name_servers" {
  value = module.environment.public_dns_name_servers
}

output "workload_service_accounts" {
  value = module.environment.workload_service_accounts
}

output "certificate_map_name" {
  value = module.environment.certificate_map_name
}

output "private_ca_pool" {
  value = module.environment.private_ca_pool
}
