locals {
  environment = "prod"
  tags = {
    environment = "prod"
    managed_by  = "terraform"
    project     = "azure-aks-gitops-platform"
  }
}

module "network" {
  source = "../../modules/network-hub-spoke"

  resource_group_name             = "rg-aks-gitops-${local.environment}"
  location                        = var.location
  environment                     = local.environment
  hub_address_space               = ["10.30.0.0/16"]
  spoke_address_space             = ["10.40.0.0/16"]
  aks_subnet_prefix               = "10.40.0.0/20"
  private_endpoints_subnet_prefix = "10.40.16.0/24"
  firewall_subnet_prefix          = "10.30.1.0/26"
  bastion_subnet_prefix           = "10.30.2.0/26"
  log_retention_days              = 90
  tags                            = local.tags
}

module "acr" {
  source = "../../modules/acr-registry"

  registry_name               = var.registry_name
  resource_group_name         = module.network.resource_group_name
  location                    = module.network.location
  private_endpoints_subnet_id = module.network.private_endpoints_subnet_id
  log_analytics_workspace_id  = module.network.log_analytics_workspace_id
  zone_redundancy_enabled     = true
  retention_days              = 90
  tags                        = local.tags
}

module "aks" {
  source = "../../modules/aks-cluster"

  cluster_name               = "aks-gitops-${local.environment}"
  resource_group_name        = module.network.resource_group_name
  location                   = module.network.location
  dns_prefix                 = "aks-gitops-${local.environment}"
  sku_tier                   = "Standard"
  private_cluster_enabled    = true
  aks_subnet_id              = module.network.aks_subnet_id
  log_analytics_workspace_id = module.network.log_analytics_workspace_id
  acr_id                     = module.acr.acr_id
  admin_group_object_ids     = var.admin_group_object_ids
  system_vm_size             = "Standard_D4s_v5"
  min_node_count             = 3
  max_node_count             = 10
  availability_zones         = ["1", "2", "3"]
  tags                       = local.tags
}

module "keyvault" {
  source = "../../modules/keyvault-identity"

  key_vault_name              = var.key_vault_name
  resource_group_name         = module.network.resource_group_name
  location                    = module.network.location
  tenant_id                   = var.tenant_id
  private_endpoints_subnet_id = module.network.private_endpoints_subnet_id
  log_analytics_workspace_id  = module.network.log_analytics_workspace_id
  oidc_issuer_url             = module.aks.oidc_issuer_url
  workload_namespace          = "orders"
  workload_service_account    = "orders-microservice"
  tags                        = local.tags
}
