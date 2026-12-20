variable "resource_group_name" {
  description = "Name of the resource group for Hub-Spoke networking and observability."
  type        = string
}

variable "location" {
  description = "Azure region for all networking resources."
  type        = string
}

variable "environment" {
  description = "Target deployment environment (dev or prod)."
  type        = string
}

variable "hub_address_space" {
  description = "CIDR block for the Hub virtual network."
  type        = list(string)
  default     = ["10.10.0.0/16"]
}

variable "spoke_address_space" {
  description = "CIDR block for the AKS Spoke virtual network."
  type        = list(string)
  default     = ["10.20.0.0/16"]
}

variable "aks_subnet_prefix" {
  description = "CIDR prefix for the AKS node pool subnet."
  type        = string
  default     = "10.20.0.0/20"
}

variable "private_endpoints_subnet_prefix" {
  description = "CIDR prefix for private endpoints subnet (ACR, Key Vault)."
  type        = string
  default     = "10.20.16.0/24"
}

variable "firewall_subnet_prefix" {
  description = "CIDR prefix for AzureFirewallSubnet in the Hub VNet."
  type        = string
  default     = "10.10.1.0/26"
}

variable "bastion_subnet_prefix" {
  description = "CIDR prefix for AzureBastionSubnet in the Hub VNet."
  type        = string
  default     = "10.10.2.0/26"
}

variable "log_retention_days" {
  description = "Retention period in days for the central Log Analytics Workspace."
  type        = number
  default     = 30
}

variable "tags" {
  description = "Common resource tags applied across all networking resources."
  type        = map(string)
  default     = {}
}
