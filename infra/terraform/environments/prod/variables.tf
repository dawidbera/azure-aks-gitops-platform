variable "location" {
  description = "Azure region for production deployment."
  type        = string
  default     = "westeurope"
}

variable "tenant_id" {
  description = "Entra ID tenant UUID."
  type        = string
  default     = "00000000-0000-0000-0000-000000000000"
}

variable "registry_name" {
  description = "Globally unique ACR name for prod."
  type        = string
  default     = "acraksgitopsprod001"
}

variable "key_vault_name" {
  description = "Globally unique Key Vault name for prod."
  type        = string
  default     = "kv-aks-gitops-prod-001"
}

variable "admin_group_object_ids" {
  description = "Entra ID group object IDs granted AKS cluster admin privileges."
  type        = list(string)
  default     = ["22222222-2222-2222-2222-222222222222"]
}
