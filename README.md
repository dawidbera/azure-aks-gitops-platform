# Azure AKS GitOps & Multi-Cloud Platform Blueprint

A Principal-level DevOps and Platform Engineering blueprint for Microsoft Azure (`azure-aks-gitops-platform`), combining modular **Terraform (`azurerm`)** Hub-Spoke Landing Zones, **AKS with Cilium eBPF CNI & Entra Workload Identity**, **Istio `STRICT` mTLS**, **Argo CD + Argo Rollouts** automated canary rollbacks, **Kyverno CEL + Syft/Trivy/Cosign** supply-chain security, **Ansible/Packer** CIS Level 1 hardening, and a **Strangler-Fig** legacy modernization proxy.

> [!NOTE]
> All Terraform static/mocked tests, Ansible/Packer validations, Kyverno CEL policy tests, supply-chain scans, and end-to-end KinD Strangler-Fig & Canary Rollback workflows run 100% locally at zero Azure cost.

---

## Demo

![Platform Verification Demo](docs/assets/demo.gif)

---

## Platform Architecture

```mermaid
flowchart TB
    subgraph Azure["Azure Target Architecture (Terraform azurerm)"]
        Hub["Hub VNet (Azure Firewall / Bastion)"]
        Spoke["Spoke VNet (AKS Subnet + Private Endpoints)"]
        AKS["AKS Cluster (OIDC + Workload Identity + Cilium)"]
        ACR["Azure Container Registry (Premium + Private Endpoint)"]
        KV["Azure Key Vault (RBAC + Purge Protection)"]
        Hub <-->|VNet Peering| Spoke
        Spoke --> AKS
        AKS --> ACR
        AKS --> KV
    end

    subgraph CI["Dual CI/CD & Supply Chain"]
        GHA["GitHub Actions (OIDC)"]
        AZDO["Azure Pipelines (azure-pipelines.yml)"]
        SEC["Syft SPDX SBOM + Trivy + Cosign"]
        GHA --> SEC
        AZDO --> SEC
        SEC --> ACR
    end

    subgraph GitOps["Kubernetes Platform Layer (Verified on KinD)"]
        Argo["Argo CD ApplicationSet"]
        Roll["Argo Rollouts (Canary + AnalysisTemplate)"]
        Mesh["Istio Service Mesh (STRICT mTLS)"]
        Prom["Prometheus SLI Metrics"]
        Kyr["Kyverno CEL (Tag + Non-Root + Cosign)"]
        Argo --> Roll --> Mesh
        Roll --> Prom
        Kyr --> Roll
    end

    subgraph Hybrid["Hybrid Hardening & Legacy Migration"]
        Packer["Packer Golden Image (CIS L1)"]
        Ansible["Ansible cis_baseline Role"]
        GW["Strangler-Fig Istio VirtualService"]
        Legacy["Python Legacy Monolith"]
        Micro["Go Orders Microservice"]
        Packer --> Ansible
        GW --> Legacy
        GW --> Micro
    end

    ACR --> Argo
```

---

## Supply Chain & Canary Rollback Lifecycle

```mermaid
sequenceDiagram
    autonumber
    actor Eng as Platform / App Engineer
    participant CI as GitHub Actions / Azure Pipelines
    participant Sec as Syft + Trivy + Cosign
    participant Reg as OCI Registry (ACR / GHCR)
    participant GitOps as Argo CD + Argo Rollouts
    participant Mesh as Istio Mesh (STRICT mTLS)
    participant Prom as Prometheus SLI

    Eng->>CI: Push commit / PR
    CI->>CI: Run unit tests, Terraform, Ansible & Packer checks
    CI->>Sec: Emit SPDX SBOM (Syft) & scan CVEs (Trivy)
    alt High or Critical CVE Detected
        Sec-->>CI: Fail pipeline
    else Clean Image
        Sec->>Reg: Push OCI image + Cosign signature
        CI->>GitOps: Update GitOps image tag
        GitOps->>Mesh: Shift 20% traffic to Canary revision
        GitOps->>Prom: Evaluate error_rate < 1% & p99 < 250ms
        alt SLI Breached
            Prom-->>GitOps: AnalysisRun Failed
            GitOps->>Mesh: Automatic rollback to 100% stable
        else SLI Healthy
            GitOps->>Mesh: Promote 20% -> 50% -> 100%
        end
    end
```

---

## Platform Configuration Model

```mermaid
classDiagram
    class TenantConfig {
        +string tenantName
        +string environment
        +string namespace
        +string imageRepository
        +string imageTag
        +bool mtlsStrict
        +CanaryPolicy canary
    }
    class CanaryPolicy {
        +int initialWeight
        +int stepWeight
        +string pauseDuration
        +float maxErrorRate
        +int maxP99LatencyMs
    }
    class ArchitectureDecisionRecord {
        +string id
        +string title
        +string status
        +string context
        +string decision
        +string consequences
    }
    TenantConfig "1" *-- "1" CanaryPolicy : configures
```

---

## Workload & Platform Interfaces

### Workload HTTP Contracts (`orders-microservice` & `legacy-monolith`)

| Endpoint | Purpose | Response Schema |
| --- | --- | --- |
| `GET /healthz` | Kubernetes liveness probe | `{ "status": "ok", "service": str }` |
| `GET /readyz` | Readiness probe (verifies optional secret mount) | `{ "ready": true, "version": str }` |
| `GET /metrics` | Prometheus exposition (`http_requests_total`, `http_request_duration_seconds`) | `text/plain; version=0.0.4` |
| `GET /api/orders/{id}` | Order lookup for Strangler-Fig & canary verification | `{ "order_id": str, "status": str, "served_by": "legacy" \| "microservice" }` |
| `POST /api/orders` | Create order (supports `X-Chaos-Fail: true` fault injection) | `{ "order_id": str, "created_at": str, "served_by": str }` |

### Tenant Contract (`gitops/tenants/<env>/values.yaml`)

- [Staging Tenant Values](gitops/tenants/staging/values.yaml)
- [Production Tenant Values](gitops/tenants/prod/values.yaml)

---

## Repository Structure

| Path | Purpose |
| --- | --- |
| `infra/terraform/` | Modular `azurerm` Terraform (`network-hub-spoke`, `aks-cluster`, `acr-registry`, `keyvault-identity`), `dev`/`prod` environments, and mocked `terraform test` suite |
| `gitops/` | Argo CD `ApplicationSet`, Istio `STRICT` mTLS & `AuthorizationPolicy`, Kyverno CEL policies & tests, Prometheus rules, Argo Rollouts `Rollout` + `AnalysisTemplate`, and Strangler-Fig `VirtualService` |
| `services/` | Go `orders-microservice` (Prometheus metrics + chaos injection) and Python `legacy-monolith` with non-root multi-stage Dockerfiles and unit tests |
| `ansible/` & `packer/` | CIS Level 1 Ansible hardening role (`cis_baseline`), Molecule test scenario, and Azure `azure-arm` Packer template |
| `tests/integration/` | Local KinD bootstrap, Strangler-Fig routing test, Argo Rollouts canary rollback test, and ephemeral Cosign signing verification |
| `docs/` | Pre-Sales Architecture Blueprint, 5 formal ADRs (`ADR-001` to `ADR-005`), and VHS demo script |
| `.github/workflows/` & `.azure-pipelines/` | Dual CI/CD definitions for GitHub Actions and Azure DevOps |

---

## Local Verification & Quickstart

### 1. Run All Static, Policy, Hardening & Service Gates

```bash
make verify-all
```

This executes:
- `terraform fmt -check -recursive infra/terraform`
- `terraform validate` (`dev` and `prod`) + mocked `terraform test`
- `tflint --recursive --chdir=infra/terraform` and `checkov -d infra/terraform --quiet`
- `go test -race ./...` and `pytest services/legacy-monolith/tests`
- `kubectl kustomize` + `kyverno test gitops/platform`
- `ansible-lint ansible/` and `packer validate packer/ubuntu-cis-runner.pkr.hcl`

### 2. Verify Supply Chain Security (Syft, Trivy & Cosign)

```bash
make supply-chain
```

Builds both container images, generates an SPDX SBOM with `syft`, fails on any `HIGH`/`CRITICAL` CVE with `trivy`, and verifies OCI signature creation/validation via `cosign` against an ephemeral local `registry:2` container.

### 3. Verify Strangler-Fig & Canary Rollback on Local KinD

```bash
make kind-up
make verify-strangler
make verify-canary
make kind-down
```

---

## Principal Architecture & Pre-Sales Deliverables

- [Pre-Sales Architecture Blueprint](docs/presales-blueprint.md)
- [ADR-001: Target AKS over ARO](docs/adr/ADR-001-aks-vs-openshift-aro.md)
- [ADR-002: Cilium eBPF CNI + Istio L7 Mesh](docs/adr/ADR-002-cilium-vs-istio-mesh.md)
- [ADR-003: Argo Rollouts Canary & Prometheus SLI Gates](docs/adr/ADR-003-argo-rollouts-canary.md)
- [ADR-004: Entra Workload Identity & Key Vault RBAC](docs/adr/ADR-004-workload-identity-secrets.md)
- [ADR-005: Istio Strangler-Fig Legacy Modernization](docs/adr/ADR-005-strangler-fig-migration.md)
