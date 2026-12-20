# ADR-005: Modernize Legacy Workloads via Istio Strangler-Fig Migration Pattern

- **Status:** Accepted
- **Date:** 2026-12-20
- **Deciders:** Principal Architecture & Application Modernization Team

## Context

Monolithic enterprise applications (`legacy-monolith`) cannot be rewritten and swapped in a single cutover without unacceptable business risk. Product teams need a mechanism to extract bounded contexts (`orders-microservice`) into Go microservices on AKS incrementally while maintaining a single unified API contract.

## Decision

We implement the **Strangler-Fig pattern** at the Istio Ingress Gateway (`orders-strangler-fig` `VirtualService`), routing `/api/orders` traffic using weighted splits (`20%` microservice / `80%` legacy) alongside an explicit `X-Migration-Target: microservice` header override for deterministic canary and QA validation.

## Alternatives Considered

1. **Big-Bang Rewrite:** High probability of schedule slip, parity bugs, and catastrophic rollback complexity.
2. **DNS / Load-Balancer Cutover per Service:** Lacks path-level granularity and header-based dark-launch testing.

## Consequences

- **Positive:** Business stakeholders observe continuous incremental value delivery with instant rollback by shifting `VirtualService` weights back to `100%` legacy.
- **Positive:** Both services expose identical `/api/orders/{id}` JSON schemas and `X-Served-By` telemetry headers for parity verification.
- **Negative / Trade-off:** Requires temporary dual-run infrastructure and careful data-ownership boundaries during coexistence phases.
