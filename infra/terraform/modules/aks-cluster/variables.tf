variable "cluster_name" {
  description = "Name of the AKS cluster."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group name containing the AKS cluster."
  type        = string
}

variable "location" {
  description = "Azure region for the AKS cluster."
  type        = string
}

variable "dns_prefix" {
  description = "DNS prefix for the AKS API server."
  type        = string
}

variable "sku_tier" {
  description = "AKS control plane SKU tier (Free or Standard)."
  type        = string
  default     = "Standard"
}

variable "kubernetes_version" {
  description = "Kubernetes control plane version."
  type        = string
  default     = "1.30"
}

variable "private_cluster_enabled" {
  description = "Whether the AKS API server is exposed only via private endpoint."
  type        = bool
  default     = true
}

variable "authorized_ip_ranges" {
  description = "Authorized CIDR ranges when private_cluster_enabled is false."
  type        = list(string)
  default     = []
}

variable "aks_subnet_id" {
  description = "Subnet ID for the AKS default node pool."
  type        = string
}

variable "log_analytics_workspace_id" {
  description = "Log Analytics Workspace ID for Container Insights and diagnostic logs."
  type        = string
}

variable "acr_id" {
  description = "Resource ID of the Azure Container Registry to grant AcrPull access."
  type        = string
}

variable "admin_group_object_ids" {
  description = "Entra ID group object IDs granted cluster admin access via Azure RBAC."
  type        = list(string)
  default     = []
}

variable "system_vm_size" {
  description = "VM SKU for the system node pool."
  type        = string
  default     = "Standard_D4s_v5"
}

variable "min_node_count" {
  description = "Minimum autoscaler node count for the system pool."
  type        = number
  default     = 2
}

variable "max_node_count" {
  description = "Maximum autoscaler node count for the system pool."
  type        = number
  default     = 5
}

variable "availability_zones" {
  description = "Availability zones for the AKS system node pool."
  type        = list(string)
  default     = ["1", "2", "3"]
}

variable "service_cidr" {
  description = "Kubernetes service CIDR block (non-overlapping with VNet)."
  type        = string
  default     = "172.16.0.0/16"
}

variable "dns_service_ip" {
  description = "CoreDNS service IP inside service_cidr."
  type        = string
  default     = "172.16.0.10"
}

variable "tags" {
  description = "Resource tags applied to the AKS cluster."
  type        = map(string)
  default     = {}
}
