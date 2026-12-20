variable "location" {
  description = "Azure region for dev deployment."
  type        = string
  default     = "westeurope"
}

variable "tenant_id" {
  description = "Entra ID tenant UUID."
  type        = string
  default     = "00000000-0000-0000-0000-000000000000"
}

variable "registry_name" {
  description = "Globally unique ACR name for dev."
  type        = string
  default     = "acraksgitopsdev001"
}

variable "key_vault_name" {
  description = "Globally unique Key Vault name for dev."
  type        = string
  default     = "kv-aks-gitops-dev-001"
}

variable "admin_group_object_ids" {
  description = "Entra ID group object IDs granted AKS cluster admin privileges."
  type        = list(string)
  default     = ["11111111-1111-1111-1111-111111111111"]
}

variable "authorized_ip_ranges" {
  description = "Allowed CIDR ranges for dev AKS API server when public."
  type        = list(string)
  default     = ["203.0.113.0/24"]
}
