# ADR-001: Select Azure Kubernetes Service (AKS) as Target Platform over ARO

- **Status:** Accepted
- **Date:** 2026-12-20
- **Deciders:** Platform Architecture Team

## Context

The organization is expanding an existing AWS EKS engineering footprint into Microsoft Azure while supporting hybrid VM build runners. We need a managed Kubernetes platform that maximizes Terraform IaC portability, minimizes licensing overhead, and integrates natively with upstream CNCF GitOps and policy tooling.

## Decision

We select **Azure Kubernetes Service (AKS)** (`Standard` tier, private cluster mode, Azure RBAC + Entra ID integration) as the primary Azure runtime rather than Azure Red Hat OpenShift (ARO).

## Alternatives Considered

1. **Azure Red Hat OpenShift (ARO):** Provides an opinionated enterprise PaaS with built-in OAuth, SCCs, and Red Hat support, but carries significant per-vCPU licensing costs and couples platform automation to OpenShift-specific CRDs (`Route`, `DeploymentConfig`).
2. **Self-Managed Kubernetes on Azure VMs:** Eliminates managed control plane fees but introduces unacceptable Day-2 operational burden for etcd backups, control-plane patching, and HA upgrades.

## Consequences

- **Positive:** Upstream Kubernetes APIs allow identical GitOps manifests (`Argo Rollouts`, `Istio`, `Kyverno`) to run on AKS and local KinD clusters at zero cloud cost.
- **Positive:** Lower TCO via AKS Standard SLA pricing, Ephemeral OS disks, and native Azure CNI Powered by Cilium.
- **Negative / Trade-off:** Platform engineers must explicitly assemble admission security (`Kyverno`), ingress/mesh (`Istio`), and GitOps (`Argo CD`) rather than relying on an integrated PaaS distribution.
