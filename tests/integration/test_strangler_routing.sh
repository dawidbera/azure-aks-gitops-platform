#!/usr/bin/env bash
set -euo pipefail

echo "[Strangler-Fig] Verifying Istio PeerAuthentication STRICT mTLS..."
mtls_mode="$(kubectl get peerauthentication orders-strict-mtls -n orders -o jsonpath='{.spec.mtls.mode}')"
if [[ "${mtls_mode}" != "STRICT" ]]; then
  echo "ERROR: Expected PeerAuthentication mode=STRICT, got '${mtls_mode}'"
  exit 1
fi
echo "OK: PeerAuthentication mode=${mtls_mode}"

LOCAL_PORT="$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1]); s.close()')"
kubectl port-forward --address 127.0.0.1 -n istio-system svc/istio-ingressgateway "${LOCAL_PORT}:80" >/tmp/pf-strangler.log 2>&1 &
PF_PID=$!
trap 'kill ${PF_PID} >/dev/null 2>&1 || true' EXIT

for i in $(seq 1 30); do
  if curl -sf "http://127.0.0.1:${LOCAL_PORT}/api/orders/123" >/dev/null 2>&1; then
    break
  fi
  sleep 1
done

echo "[Strangler-Fig] Sending 30 weighted requests to /api/orders/123..."
legacy_count=0
micro_count=0
for i in $(seq 1 30); do
  served_by="$(curl -sS "http://127.0.0.1:${LOCAL_PORT}/api/orders/123" | python3 -c "import sys,json; print(json.load(sys.stdin)['served_by'])")"
  if [[ "${served_by}" == "legacy" ]]; then
    legacy_count=$((legacy_count + 1))
  elif [[ "${served_by}" == "microservice" ]]; then
    micro_count=$((micro_count + 1))
  else
    echo "ERROR: Unexpected served_by='${served_by}'"
    exit 1
  fi
done
echo "Weighted split results -> legacy=${legacy_count}, microservice=${micro_count}"

if [[ "${legacy_count}" -eq 0 || "${micro_count}" -eq 0 ]]; then
  echo "ERROR: Expected traffic to reach both legacy and microservice backends"
  exit 1
fi

echo "[Strangler-Fig] Verifying header override X-Migration-Target: microservice..."
for i in $(seq 1 5); do
  served_by="$(curl -sS -H 'X-Migration-Target: microservice' "http://127.0.0.1:${LOCAL_PORT}/api/orders/123" | python3 -c "import sys,json; print(json.load(sys.stdin)['served_by'])")"
  if [[ "${served_by}" != "microservice" ]]; then
    echo "ERROR: Expected header override to route to microservice, got '${served_by}'"
    exit 1
  fi
done
echo "PASS: Strangler-Fig weighted routing and header override verified under STRICT mTLS."
