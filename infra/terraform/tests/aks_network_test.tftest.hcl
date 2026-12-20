mock_provider "azurerm" {}

run "dev_hub_spoke_and_aks_plan" {
  command = plan

  module {
    source = "./environments/dev"
  }

  assert {
    condition     = module.network.resource_group_name == "rg-aks-gitops-dev"
    error_message = "Expected dev resource group naming convention rg-aks-gitops-dev."
  }

  assert {
    condition     = module.aks.cluster_name == "aks-gitops-dev"
    error_message = "Expected dev AKS cluster name aks-gitops-dev."
  }

  assert {
    condition     = output.aks_cluster_name == "aks-gitops-dev"
    error_message = "Expected dev output aks_cluster_name to match aks-gitops-dev."
  }
}

run "prod_security_posture_plan" {
  command = plan

  module {
    source = "./environments/prod"
  }

  assert {
    condition     = module.network.resource_group_name == "rg-aks-gitops-prod"
    error_message = "Expected prod resource group naming convention rg-aks-gitops-prod."
  }

  assert {
    condition     = module.aks.cluster_name == "aks-gitops-prod"
    error_message = "Expected prod AKS cluster name aks-gitops-prod."
  }
}

run "aks_module_security_defaults" {
  command = plan

  module {
    source = "./modules/aks-cluster"
  }

  variables {
    cluster_name               = "aks-test"
    resource_group_name        = "rg-test"
    location                   = "westeurope"
    dns_prefix                 = "aks-test"
    aks_subnet_id              = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.Network/virtualNetworks/vnet/subnets/snet-aks"
    log_analytics_workspace_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.OperationalInsights/workspaces/law"
    acr_id                     = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.ContainerRegistry/registries/acrtest"
  }

  assert {
    condition     = azurerm_kubernetes_cluster.this.oidc_issuer_enabled == true
    error_message = "OIDC issuer must be enabled for Workload Identity."
  }

  assert {
    condition     = azurerm_kubernetes_cluster.this.workload_identity_enabled == true
    error_message = "Workload Identity must be enabled on AKS."
  }

  assert {
    condition     = azurerm_kubernetes_cluster.this.private_cluster_enabled == true
    error_message = "AKS module must default to private_cluster_enabled = true."
  }

  assert {
    condition     = azurerm_kubernetes_cluster.this.local_account_disabled == true
    error_message = "AKS must disable local accounts."
  }

  assert {
    condition     = azurerm_kubernetes_cluster.this.azure_policy_enabled == true
    error_message = "AKS must enable Azure Policy add-on."
  }
}

run "keyvault_module_security_defaults" {
  command = plan

  module {
    source = "./modules/keyvault-identity"
  }

  variables {
    key_vault_name              = "kv-test-001"
    resource_group_name         = "rg-test"
    location                    = "westeurope"
    tenant_id                   = "00000000-0000-0000-0000-000000000000"
    private_endpoints_subnet_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.Network/virtualNetworks/vnet/subnets/snet-pe"
    log_analytics_workspace_id  = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.OperationalInsights/workspaces/law"
    oidc_issuer_url             = "https://westeurope.oic.prod-aks.azure.com/00000000-0000-0000-0000-000000000000/11111111-1111-1111-1111-111111111111/"
  }

  assert {
    condition     = azurerm_key_vault.this.purge_protection_enabled == true
    error_message = "Key Vault must enable purge protection."
  }

  assert {
    condition     = azurerm_key_vault.this.rbac_authorization_enabled == true
    error_message = "Key Vault must use RBAC authorization."
  }

  assert {
    condition     = azurerm_key_vault.this.public_network_access_enabled == false
    error_message = "Key Vault must disable public network access."
  }
}
