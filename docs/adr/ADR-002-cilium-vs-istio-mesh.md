# ADR-002: Combine Cilium eBPF CNI with Istio L7 Mesh for Canary Routing

- **Status:** Accepted
- **Date:** 2026-12-20
- **Deciders:** Platform Architecture Team

## Context

Production microservices require both high-throughput L3/L4 network policy enforcement on AKS and fine-grained L7 HTTP traffic splitting (weighted routing and header-based overrides) for Argo Rollouts progressive delivery and Strangler-Fig migration.

## Decision

We configure AKS with **Azure CNI Powered by Cilium** (`network_data_plane = "cilium"`) for kernel-level eBPF networking and deploy **Istio** (`PeerAuthentication` `STRICT` mTLS + `AuthorizationPolicy` + `VirtualService`) for L7 service mesh governance and Argo Rollouts traffic management.

## Alternatives Considered

1. **Cilium Service Mesh Only:** Reduces sidecar memory footprint, but Argo Rollouts' native `VirtualService` traffic-routing integration and fine-grained header-based Strangler-Fig rules are more mature in Istio today.
2. **Istio on Legacy Kubenet / Calico:** Loses eBPF socket-level performance and Azure CNI Cilium observability advantages.

## Consequences

- **Positive:** Zero-trust pod-to-pod identity via SPIFFE mTLS (`STRICT`) with deterministic HTTP weighted splits (`20/80` Strangler-Fig and `20 -> 50 -> 100` canary).
- **Positive:** Dedicated `portLevelMtls` exceptions allow non-mesh control plane components (e.g., Argo Rollouts querying Prometheus port `9090`) while keeping workload ports strictly encrypted.
- **Negative / Trade-off:** Sidecar proxies consume ~50–100Mi RAM per pod and require `baseline`/`privileged` PodSecurityAdmission on namespaces unless Istio CNI or Ambient mode is enabled.
