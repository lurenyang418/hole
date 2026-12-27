#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
IMAGE=${1:-${IMAGE:-ghcr.io/lurenyang418/hole:ci}}

echo "==> Validating shell scripts"
bash -n "${ROOT_DIR}"/scripts/*.sh

echo "==> Building linux/amd64 image (${IMAGE})"
IMAGE="${IMAGE}" PLATFORMS="linux/amd64" PUSH="0" "${ROOT_DIR}/scripts/build.sh"

echo "==> Verifying bundled UI"
"${ROOT_DIR}/scripts/verify-ui.sh" "${IMAGE}"

echo "==> Validating example config"
"${ROOT_DIR}/scripts/validate-config.sh" "${IMAGE}"

echo "==> Running smoke test"
"${ROOT_DIR}/scripts/smoke-test.sh" "${IMAGE}"

echo "==> Validating Compose examples"
MIHOMO_IMAGE="${IMAGE}" APP_IMAGE="busybox:1.36" \
  docker compose -f "${ROOT_DIR}/examples/compose.yaml" config >/dev/null
MIHOMO_IMAGE="${IMAGE}" APP_IMAGE="busybox:1.36" \
  docker compose -f "${ROOT_DIR}/examples/compose.host-proxy.yaml" config >/dev/null
MIHOMO_IMAGE="${IMAGE}" APP_IMAGE="busybox:1.36" \
  docker compose -f "${ROOT_DIR}/examples/app-with-proxy.yaml" config >/dev/null

echo "==> Asserting safe port publishing"
test "$(MIHOMO_IMAGE="${IMAGE}" docker compose -f "${ROOT_DIR}/examples/compose.yaml" config --format json \
  | jq '[.services.mihomo.ports[] | select(.target == 7890)] | length')" = 0
MIHOMO_IMAGE="${IMAGE}" docker compose -f "${ROOT_DIR}/examples/compose.host-proxy.yaml" config --format json \
  | jq -e '[.services.mihomo.ports[] | select(.target == 7890 and .published == "7890" and .host_ip == "127.0.0.1")] | length == 1' >/dev/null

echo "==> Building linux/arm64 image (${IMAGE})"
IMAGE="${IMAGE}" PLATFORMS="linux/arm64" PUSH="0" "${ROOT_DIR}/scripts/build.sh"

echo "==> All validations passed"
