output "aks_cluster_name" {
  description = "Production AKS cluster name."
  value       = module.aks.cluster_name
}

output "acr_login_server" {
  description = "Production ACR login server."
  value       = module.acr.login_server
}

output "workload_identity_client_id" {
  description = "Workload identity client ID for orders-microservice in prod."
  value       = module.keyvault.workload_identity_client_id
}
