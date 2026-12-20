output "key_vault_id" {
  description = "Resource ID of the Azure Key Vault."
  value       = azurerm_key_vault.this.id
}

output "key_vault_uri" {
  description = "Vault URI for secret access."
  value       = azurerm_key_vault.this.vault_uri
}

output "workload_identity_client_id" {
  description = "Client ID of the Workload Identity annotated on Kubernetes ServiceAccount."
  value       = azurerm_user_assigned_identity.workload.client_id
}
