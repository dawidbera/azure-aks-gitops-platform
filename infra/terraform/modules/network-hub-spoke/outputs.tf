output "resource_group_name" {
  description = "Created resource group name."
  value       = azurerm_resource_group.this.name
}

output "location" {
  description = "Deployed Azure region."
  value       = azurerm_resource_group.this.location
}

output "log_analytics_workspace_id" {
  description = "Resource ID of the Log Analytics Workspace."
  value       = azurerm_log_analytics_workspace.this.id
}

output "hub_vnet_id" {
  description = "Resource ID of the Hub virtual network."
  value       = azurerm_virtual_network.hub.id
}

output "spoke_vnet_id" {
  description = "Resource ID of the Spoke virtual network."
  value       = azurerm_virtual_network.spoke.id
}

output "aks_subnet_id" {
  description = "Resource ID of the AKS node subnet."
  value       = azurerm_subnet.aks.id
}

output "private_endpoints_subnet_id" {
  description = "Resource ID of the Private Endpoints subnet."
  value       = azurerm_subnet.private_endpoints.id
}
