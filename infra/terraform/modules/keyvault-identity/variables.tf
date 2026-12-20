variable "key_vault_name" {
  description = "Globally unique name for the Azure Key Vault."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group name containing Key Vault and Workload Identity."
  type        = string
}

variable "location" {
  description = "Azure region for Key Vault and Workload Identity."
  type        = string
}

variable "tenant_id" {
  description = "Entra ID tenant UUID."
  type        = string
}

variable "private_endpoints_subnet_id" {
  description = "Subnet ID where the Key Vault private endpoint is deployed."
  type        = string
}

variable "log_analytics_workspace_id" {
  description = "Log Analytics Workspace ID for Key Vault audit logging."
  type        = string
}

variable "oidc_issuer_url" {
  description = "AKS OIDC issuer URL for Workload Identity federation."
  type        = string
}

variable "workload_namespace" {
  description = "Kubernetes namespace bound to the federated Workload Identity."
  type        = string
  default     = "orders"
}

variable "workload_service_account" {
  description = "Kubernetes ServiceAccount name bound to the federated Workload Identity."
  type        = string
  default     = "orders-microservice"
}

variable "tags" {
  description = "Common resource tags."
  type        = map(string)
  default     = {}
}
