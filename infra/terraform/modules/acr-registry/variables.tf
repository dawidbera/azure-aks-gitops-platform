variable "registry_name" {
  description = "Globally unique Azure Container Registry name (alphanumeric only)."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group name containing the ACR."
  type        = string
}

variable "location" {
  description = "Azure region for the ACR."
  type        = string
}

variable "private_endpoints_subnet_id" {
  description = "Subnet ID where the ACR private endpoint will be deployed."
  type        = string
}

variable "log_analytics_workspace_id" {
  description = "Log Analytics Workspace ID for ACR diagnostic logs."
  type        = string
}

variable "public_network_access_enabled" {
  description = "Whether public network access is allowed on the ACR."
  type        = bool
  default     = false
}

variable "zone_redundancy_enabled" {
  description = "Enable zone redundancy for the Premium ACR."
  type        = bool
  default     = true
}

variable "retention_days" {
  description = "Days to retain untagged manifests in ACR."
  type        = number
  default     = 30
}

variable "tags" {
  description = "Resource tags applied to the ACR and private endpoint."
  type        = map(string)
  default     = {}
}
