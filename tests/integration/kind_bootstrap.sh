#!/usr/bin/env bash
set -euo pipefail

CLUSTER_NAME="${1:-aks-gitops-local}"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

echo "[1/6] Ensuring KinD cluster '${CLUSTER_NAME}' exists..."
if ! kind get clusters | grep -qx "${CLUSTER_NAME}"; then
  kind create cluster --name "${CLUSTER_NAME}" --image kindest/node:v1.31.2 --wait 120s
else
  kind export kubeconfig --name "${CLUSTER_NAME}"
fi

echo "[2/6] Building and loading workload images into KinD..."
docker build -t orders-microservice:1.0.0 "${ROOT_DIR}/services/orders-microservice"
docker build -t legacy-monolith:1.0.0 "${ROOT_DIR}/services/legacy-monolith"
kind load docker-image orders-microservice:1.0.0 --name "${CLUSTER_NAME}"
kind load docker-image legacy-monolith:1.0.0 --name "${CLUSTER_NAME}"

echo "[3/6] Installing Istio, Argo Rollouts, and Prometheus..."
if ! command -v istioctl >/dev/null 2>&1; then
  ISTIO_VER="$(curl -sSfL https://api.github.com/repos/istio/istio/releases/latest | python3 -c "import sys,json; print(json.load(sys.stdin)['tag_name'])")"
  mkdir -p "${HOME}/.local/bin"
  curl -sSfL "https://github.com/istio/istio/releases/download/${ISTIO_VER}/istioctl-${ISTIO_VER}-linux-amd64.tar.gz" -o /tmp/istioctl.tar.gz
  tar -xzf /tmp/istioctl.tar.gz -C "${HOME}/.local/bin" istioctl
  rm -f /tmp/istioctl.tar.gz
  chmod +x "${HOME}/.local/bin/istioctl"
fi

helm repo add --force-update argo https://argoproj.github.io/argo-helm >/dev/null
helm repo add --force-update prometheus-community https://prometheus-community.github.io/helm-charts >/dev/null
helm repo update argo prometheus-community >/dev/null

kubectl apply -f "${ROOT_DIR}/gitops/platform/namespaces.yaml"

istioctl install -y \
  --set profile=default \
  --set components.pilot.k8s.resources.requests.cpu=50m \
  --set components.pilot.k8s.resources.requests.memory=128Mi \
  --set components.ingressGateways[0].name=istio-ingressgateway \
  --set components.ingressGateways[0].enabled=true \
  --set components.ingressGateways[0].k8s.service.type=ClusterIP \
  --set components.ingressGateways[0].k8s.resources.requests.cpu=50m \
  --set components.ingressGateways[0].k8s.resources.requests.memory=64Mi

helm upgrade --install argo-rollouts argo/argo-rollouts \
  --namespace argo-rollouts \
  --set controller.resources.requests.cpu=50m \
  --set controller.resources.requests.memory=64Mi \
  --wait --timeout 180s

helm upgrade --install prometheus prometheus-community/prometheus \
  --namespace monitoring \
  --set alertmanager.enabled=false \
  --set kube-state-metrics.enabled=false \
  --set prometheus-node-exporter.enabled=false \
  --set prometheus-pushgateway.enabled=false \
  --set server.persistentVolume.enabled=false \
  --set server.global.scrape_interval=5s \
  --set server.global.scrape_timeout=4s \
  --set server.global.evaluation_interval=5s \
  --set-string 'server.podLabels.sidecar\.istio\.io/inject=true' \
  --set server.resources.requests.cpu=50m \
  --set server.resources.requests.memory=128Mi \
  --wait --timeout 240s

cat <<'EOF' | kubectl apply -f -
apiVersion: v1
kind: Service
metadata:
  name: prometheus-operated
  namespace: monitoring
spec:
  selector:
    app.kubernetes.io/name: prometheus
    app.kubernetes.io/component: server
  ports:
    - name: web
      port: 9090
      targetPort: 9090
EOF

echo "[4/6] Applying Istio STRICT mTLS & AuthorizationPolicy..."
kubectl apply -f "${ROOT_DIR}/gitops/platform/istio-mtls.yaml"

echo "[5/6] Deploying workload services and GitOps Rollout manifests..."
kubectl apply -k "${ROOT_DIR}/gitops/apps/orders"

echo "[6/6] Waiting for workloads and Istio ingress gateway to become Ready..."
kubectl rollout status deployment/legacy-monolith -n orders --timeout=180s
for i in $(seq 1 60); do
  phase="$(kubectl get rollout orders-microservice -n orders -o jsonpath='{.status.phase}' 2>/dev/null || true)"
  ready="$(kubectl get rollout orders-microservice -n orders -o jsonpath='{.status.readyReplicas}' 2>/dev/null || true)"
  if [[ "${phase}" == "Healthy" && "${ready:-0}" -ge 1 ]]; then
    break
  fi
  sleep 3
done
kubectl get rollout orders-microservice -n orders
echo "KinD bootstrap complete."
