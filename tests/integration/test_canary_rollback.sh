#!/usr/bin/env bash
set -euo pipefail

echo "[Canary Rollback] Ensuring Rollout baseline is clean and Healthy..."
kubectl patch rollout orders-microservice -n orders --type=json \
  -p='[{"op":"replace","path":"/spec/template/spec/containers/0/env","value":[{"name":"APP_VERSION","value":"1.0.0"}]}]' >/dev/null
for _ in $(seq 1 30); do
  phase="$(kubectl get rollout orders-microservice -n orders -o jsonpath='{.status.phase}')"
  if [[ "${phase}" == "Healthy" ]]; then
    break
  fi
  sleep 2
done
if [[ "${phase}" != "Healthy" ]]; then
  echo "ERROR: Expected initial rollout phase=Healthy, got '${phase}'"
  exit 1
fi

prev_ar="$(kubectl get analysisrun -n orders --sort-by=.metadata.creationTimestamp -o jsonpath='{.items[-1].metadata.name}' 2>/dev/null || true)"

echo "[Canary Rollback] Triggering faulty canary revision (CHAOS_FAIL_ALL=true)..."
kubectl patch rollout orders-microservice -n orders --type=json \
  -p='[{"op":"add","path":"/spec/template/spec/containers/0/env/-","value":{"name":"CHAOS_FAIL_ALL","value":"true"}}]'

LOCAL_PORT="$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1]); s.close()')"
kubectl port-forward --address 127.0.0.1 -n istio-system svc/istio-ingressgateway "${LOCAL_PORT}:80" >/tmp/pf-canary.log 2>&1 &
PF_PID=$!
trap 'kill ${PF_PID} >/dev/null 2>&1 || true' EXIT

echo "[Canary Rollback] Waiting for canary weight shift (20%) and generating traffic..."
sleep 10
aborted=false
for round in $(seq 1 36); do
  for _ in $(seq 1 20); do
    curl -s -o /dev/null -H "Host: orders.platform.local" "http://127.0.0.1:${LOCAL_PORT}/api/orders/123" || true
  done
  current_phase="$(kubectl get rollout orders-microservice -n orders -o jsonpath='{.status.phase}' 2>/dev/null || true)"
  latest_ar="$(kubectl get analysisrun -n orders --sort-by=.metadata.creationTimestamp -o jsonpath='{.items[-1].metadata.name}' 2>/dev/null || true)"
  analysis_phase=""
  if [[ -n "${latest_ar}" && "${latest_ar}" != "${prev_ar}" ]]; then
    analysis_phase="$(kubectl get analysisrun "${latest_ar}" -n orders -o jsonpath='{.status.phase}' 2>/dev/null || true)"
  fi
  echo "  round=${round} rollout_phase=${current_phase} analysis_run=${latest_ar} analysis_phase=${analysis_phase}"
  if [[ "${current_phase}" == "Degraded" && "${analysis_phase}" == "Failed" ]]; then
    aborted=true
    break
  fi
  if [[ "${analysis_phase}" == "Error" ]]; then
    echo "ERROR: AnalysisRun '${latest_ar}' entered Error phase instead of Failed!"
    kubectl get analysisrun "${latest_ar}" -n orders -o yaml | tail -n 40
    exit 1
  fi
  sleep 5
done

if [[ "${aborted}" != "true" ]]; then
  echo "ERROR: Canary rollout did not abort/fail as expected!"
  kubectl get rollout,analysisrun -n orders
  exit 1
fi

echo "[Canary Rollback] Verifying VirtualService weight reverted to 100% stable..."
stable_weight="$(kubectl get virtualservice orders-canary-vs -n orders -o jsonpath='{.spec.http[0].route[0].weight}')"
canary_weight="$(kubectl get virtualservice orders-canary-vs -n orders -o jsonpath='{.spec.http[0].route[1].weight}')"
echo "VirtualService weights -> stable=${stable_weight}, canary=${canary_weight}"
if [[ "${stable_weight}" != "100" || "${canary_weight}" != "0" ]]; then
  echo "ERROR: Expected stable=100, canary=0 after rollback!"
  exit 1
fi

echo "[Canary Rollback] Restoring clean Rollout spec for subsequent runs..."
kubectl patch rollout orders-microservice -n orders --type=json \
  -p='[{"op":"replace","path":"/spec/template/spec/containers/0/env","value":[{"name":"APP_VERSION","value":"1.0.0"}]}]'
echo "PASS: Automated canary rollback triggered by Prometheus SLI error rate > 1%."
