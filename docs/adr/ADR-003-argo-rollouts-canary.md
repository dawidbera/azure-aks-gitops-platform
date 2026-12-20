# ADR-003: Adopt Argo Rollouts with Prometheus SLI Analysis for Canary Delivery

- **Status:** Accepted
- **Date:** 2026-12-20
- **Deciders:** Platform Architecture Team

## Context

Standard Kubernetes `Deployment` rolling updates only verify pod readiness probes (`/readyz`), allowing regressions that return HTTP 5xx errors or elevated tail latency under real user traffic to roll out across 100% of replicas.

## Decision

We replace `Deployment` for customer-facing microservices (`orders-microservice`) with **Argo Rollouts** (`Rollout` + `AnalysisTemplate`), gating traffic progression (`20% -> 50% -> 100%`) on live Prometheus SLI queries (`error_rate < 1%`, `p99_latency < 250ms`).

## Alternatives Considered

1. **Flagger:** Capable progressive delivery operator, but Argo Rollouts shares the Argo ecosystem with Argo CD, provides explicit step-based pause/analysis definitions, and requires fewer mutated shadow deployments.
2. **Manual Blue/Green Pipelines:** Requires human operator sign-off during release windows and increases MTTR when subtle regressions occur after traffic switch.

## Consequences

- **Positive:** Verified automated rollback on KinD: injected 5xx faults (`CHAOS_FAIL_ALL=true`) fail `AnalysisRun` and revert Istio `VirtualService` weights to `100%` stable automatically.
- **Positive:** Decouples deployment progression from CI runner timeouts—GitOps controller evaluates SLIs asynchronously inside the cluster.
- **Negative / Trade-off:** Requires reliable Prometheus metric scraping (`prometheus.io/scrape`) and careful handling of zero-traffic windows in PromQL (`clamp_min`).
