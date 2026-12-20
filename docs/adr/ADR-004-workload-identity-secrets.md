# ADR-004: Enforce Entra Workload Identity & Key Vault RBAC over Static Secrets

- **Status:** Accepted
- **Date:** 2026-12-20
- **Deciders:** Security & Platform Architecture Team

## Context

Legacy Kubernetes integrations with Azure frequently rely on long-lived Service Principal client secrets stored in Kubernetes `Secret` objects or CI/CD variables, creating credential rotation headaches and high exposure risk if etcd or CI logs are compromised.

## Decision

We enforce **Azure Entra Workload Identity** (OIDC federation between AKS `oidc_issuer_url` and `azurerm_user_assigned_identity`) paired with **Azure Key Vault RBAC** (`rbac_authorization_enabled = true`, `purge_protection_enabled = true`, private endpoints) and **GitHub Actions OIDC** for passwordless CI deployments.

## Alternatives Considered

1. **Pod-Managed Identity (v1):** Deprecated by Microsoft and relies on cluster-level NMI DaemonSets intercepting IMDS traffic.
2. **Static Kubernetes Secrets / Vault Tokens:** Requires manual rotation schedules and increases blast radius if cluster secrets are read.

## Consequences

- **Positive:** Zero static cloud credentials stored in Git, Terraform state variables, or Kubernetes `Secret` manifests.
- **Positive:** Per-service `FederatedIdentityCredential` binds a specific `system:serviceaccount:<namespace>:<sa>` subject to minimal `Key Vault Secrets User` RBAC scope.
- **Negative / Trade-off:** Requires OIDC issuer URLs and federated subject bindings to stay synchronized when migrating namespaces.
