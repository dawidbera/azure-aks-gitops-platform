#!/usr/bin/env bash
set -euo pipefail

SOURCE_IMAGE="${1:-orders-microservice:test}"
REG_PORT="$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1]); s.close()')"
REG_NAME="cosign-ephemeral-registry-${REG_PORT}"
TMP_DIR="$(mktemp -d)"

cleanup() {
  docker rm -f "${REG_NAME}" >/dev/null 2>&1 || true
  rm -rf "${TMP_DIR}"
}
trap cleanup EXIT

echo "[Cosign] Starting ephemeral OCI registry on 127.0.0.1:${REG_PORT}..."
docker run -d --rm --name "${REG_NAME}" -p "127.0.0.1:${REG_PORT}:5000" registry:2 >/dev/null

for _ in $(seq 1 20); do
  if curl -sf "http://127.0.0.1:${REG_PORT}/v2/" >/dev/null 2>&1; then
    break
  fi
  sleep 0.5
done

TARGET_IMAGE="127.0.0.1:${REG_PORT}/${SOURCE_IMAGE}"
echo "[Cosign] Pushing ${TARGET_IMAGE}..."
docker tag "${SOURCE_IMAGE}" "${TARGET_IMAGE}"
docker push "${TARGET_IMAGE}"

echo "[Cosign] Generating ephemeral signing keypair..."
export COSIGN_PASSWORD=""
(cd "${TMP_DIR}" && cosign generate-key-pair)

echo "[Cosign] Signing ${TARGET_IMAGE}..."
if cosign signing-config create --help >/dev/null 2>&1; then
  cosign signing-config create \
    --no-default-fulcio \
    --no-default-rekor \
    --no-default-oidc \
    --no-default-tsa \
    --out "${TMP_DIR}/signing-config.json"
  cosign sign --yes \
    --key "${TMP_DIR}/cosign.key" \
    --signing-config "${TMP_DIR}/signing-config.json" \
    --allow-insecure-registry \
    "${TARGET_IMAGE}"
  echo "[Cosign] Verifying signature on ${TARGET_IMAGE}..."
  cosign verify \
    --key "${TMP_DIR}/cosign.pub" \
    --rekor-threshold=0 \
    --timestamp-threshold=0 \
    --allow-insecure-registry \
    "${TARGET_IMAGE}"
else
  cosign sign --yes \
    --key "${TMP_DIR}/cosign.key" \
    --tlog-upload=false \
    --allow-insecure-registry \
    "${TARGET_IMAGE}"
  echo "[Cosign] Verifying signature on ${TARGET_IMAGE}..."
  cosign verify \
    --key "${TMP_DIR}/cosign.pub" \
    --insecure-ignore-tlog \
    --allow-insecure-registry \
    "${TARGET_IMAGE}"
fi

echo "PASS: Cosign OCI signature verified for ${TARGET_IMAGE}."
