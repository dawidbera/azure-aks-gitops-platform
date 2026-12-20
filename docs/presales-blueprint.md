# Pre-Sales Platform Architecture Blueprint: Azure AKS & GitOps

> [!NOTE]
> This blueprint frames the executive architecture, blast-radius isolation, TCO drivers, and phased legacy modernization strategy behind `azure-aks-gitops-platform` for enterprise client engagements.

## 1. Executive Summary & Business Drivers

Enterprise platform teams migrating regulated workloads to Microsoft Azure face three recurring bottlenecks:
1. **Slow, manual release gates** causing multi-hour maintenance windows and high change-failure rates.
2. **Flat network topologies and static service principals** creating large security blast radii.
3. **Big-bang monolith rewrites** that stall business feature delivery for 12–18 months.

This blueprint resolves all three via a **Hub-Spoke Azure Landing Zone**, **Zero-Trust Istio mTLS**, **Prometheus-driven Argo Rollouts canary automation**, **Sigstore Cosign + Kyverno supply-chain enforcement**, and an incremental **Strangler-Fig migration pattern**.

---

## 2. Blast-Radius Isolation Model

| Layer | Control Mechanism | Blast Radius Containment |
| --- | --- | --- |
| **Network Perimeter** | Hub-Spoke VNet peering, NSGs, private AKS API (`private_cluster_enabled = true`) | Compromised spoke workload cannot reach Hub management plane or public internet directly |
| **Identity & Secrets** | Entra Workload Identity (`OIDC` federation) + Key Vault RBAC (`purge_protection_enabled = true`) | Zero static secrets in CI or pods; each Kubernetes `ServiceAccount` has least-privilege scope |
| **Cluster & Registry** | Premium ACR with Private Endpoint, `admin_enabled = false`, Ephemeral OS disks | Eliminates shared registry credentials and reduces node persistence risk |
| **Service Mesh** | Istio `PeerAuthentication` (`STRICT` mTLS) + L7 `AuthorizationPolicy` | Blocks lateral plaintext movement; restricts paths and caller namespaces |
| **Admission & Supply Chain** | Kyverno CEL `ValidatingPolicy` + `ImageValidatingPolicy` (Cosign) | Rejects `:latest` tags, root containers, and unsigned OCI artifacts before scheduling |

---

## 3. Platform Technology Comparison Matrices

### 3.1 Managed Kubernetes: AKS vs. Azure Red Hat OpenShift (ARO)

| Evaluation Dimension | Azure Kubernetes Service (AKS) | Azure Red Hat OpenShift (ARO) |
| --- | --- | --- |
| **Control Plane Cost** | Free tier or ~$73/mo Standard SLA | Higher per-vCPU Red Hat OpenShift license premium |
| **Day-2 Flexibility** | Best-of-breed CNCF (Istio, Cilium, Argo CD, Kyverno) | Opinionated integrated OLM, OpenShift Pipelines/GitOps, built-in OAuth/SCC |
| **Compliance Posture** | Requires explicit Terraform + Policy + Kyverno hardening | Ships with strict SCCs and FIPS-aligned Red Hat CoreOS defaults |
| **Primary Recommendation** | Cloud-native teams standardizing on upstream CNCF & multi-cloud parity | Enterprises with existing OpenShift skillsets or strict Red Hat support mandates |

> See [ADR-001](adr/ADR-001-aks-vs-openshift-aro.md) for the full decision rationale.

### 3.2 Service Mesh & CNI: Cilium vs. Istio

| Evaluation Dimension | Cilium (eBPF CNI + Mesh) | Istio (Sidecar / Ambient) |
| --- | --- | --- |
| **L3/L4 Performance** | Kernel eBPF bypasses iptables overhead | Sidecar iptables interception adds ~1–2ms hop latency |
| **L7 Canary & Traffic Split** | Gateway API + Envoy DaemonSet | Mature `VirtualService` weighted routing + native Argo Rollouts integration |
| **Hybrid Recommendation** | Use **Cilium** as AKS CNI/NetworkPolicy data plane (`network_data_plane = "cilium"`) | Layer **Istio** for L7 canary splits and `AuthorizationPolicy` where Argo Rollouts requires rich HTTP routing |

> See [ADR-002](adr/ADR-002-cilium-vs-istio-mesh.md) for trade-off analysis.

---

## 4. TCO & FinOps Optimization Drivers

1. **System vs. Workload Isolation & Autoscaling:** Dedicated system pool (`only_critical_addons_enabled = true`) with cluster autoscaling (`min_count` to `max_count`) prevents over-provisioning during off-peak hours.
2. **Ephemeral OS Disks:** Provisioning `os_disk_type = "Ephemeral"` eliminates Azure Managed Disk IOPS and storage charges for stateless worker nodes while speeding up node scale-out.
3. **Zero-Cost Local Verification:** Full KinD + Istio + Argo Rollouts + Terraform `mock_provider` test loops validate 95% of platform regressions locally before spending Azure compute budget.
4. **Automated Canary Rollback:** Aborting faulty releases within ~60 seconds via Prometheus SLIs prevents prolonged incident war-rooms and SLA penalty exposure.

---

## 5. Strangler-Fig Migration Phasing

```mermaid
flowchart LR
    Phase1["Phase 1: Edge Proxy & Shadow\n(0% Prod / Header Override)"] --> Phase2["Phase 2: Canary Slice\n(20% Orders API to AKS)"]
    Phase2 --> Phase3["Phase 3: Majority Cutover\n(80% -> 100% Microservice)"]
    Phase3 --> Phase4["Phase 4: Decommission Legacy\n(Retire Monolith Endpoints)"]
```

- **Phase 1 (Shadow & Opt-In):** Route `X-Migration-Target: microservice` header requests to `orders-microservice` while keeping 100% default traffic on `legacy-monolith`.
- **Phase 2 (Weighted Slice):** Shift 20% of `/api/orders` traffic via Istio `VirtualService` while monitoring `http_requests_total` 5xx rate and p99 latency.
- **Phase 3 (Progressive Promotion):** Increase microservice weight to 50% and 100% under Argo Rollouts SLI gates.
- **Phase 4 (Decommission):** Retire migrated endpoints from the legacy codebase without downtime.

---

## 6. Architecture Decision Records Index

- [ADR-001: Target AKS over ARO for Cloud-Native Multi-Cloud Portability](adr/ADR-001-aks-vs-openshift-aro.md)
- [ADR-002: Combine Cilium eBPF CNI with Istio L7 Mesh for Canary Routing](adr/ADR-002-cilium-vs-istio-mesh.md)
- [ADR-003: Adopt Argo Rollouts with Prometheus SLI Analysis for Canary Delivery](adr/ADR-003-argo-rollouts-canary.md)
- [ADR-004: Enforce Entra Workload Identity & Key Vault RBAC over Static Secrets](adr/ADR-004-workload-identity-secrets.md)
- [ADR-005: Modernize Legacy Workloads via Envoy/Istio Strangler-Fig Pattern](adr/ADR-005-strangler-fig-migration.md)
