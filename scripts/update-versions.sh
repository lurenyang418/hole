#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
VERSIONS_FILE="${ROOT_DIR}/versions.env"
README_FILE="${ROOT_DIR}/README.md"

# shellcheck disable=SC1090
source "${VERSIONS_FILE}"

: "${MIHOMO_VERSION:?MIHOMO_VERSION is required}"
: "${MIHOMO_IMAGE_DIGEST:?MIHOMO_IMAGE_DIGEST is required}"
: "${METACUBEXD_VERSION:?METACUBEXD_VERSION is required}"
: "${METACUBEXD_SHA256:?METACUBEXD_SHA256 is required}"
: "${ALPINE_IMAGE_DIGEST:?ALPINE_IMAGE_DIGEST is required}"

ALPINE_TAG=${ALPINE_TAG:-3.22}
TOKEN=${GH_TOKEN:-${GITHUB_TOKEN:-}}
TMP_DIR=$(mktemp -d)
trap 'rm -rf "${TMP_DIR}"' EXIT

sha256_file() {
  local file=$1
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "${file}" | awk '{print $1}'
  else
    shasum -a 256 "${file}" | awk '{print $1}'
  fi
}

github_latest_tag() {
  local repo=$1
  local -a curl_args=(
    --fail
    --silent
    --show-error
    --location
    --retry 3
    -H "Accept: application/vnd.github+json"
  )
  if [[ -n "${TOKEN}" ]]; then
    curl_args+=(-H "Authorization: Bearer ${TOKEN}")
  fi

  curl "${curl_args[@]}" "https://api.github.com/repos/${repo}/releases/latest" \
    | jq -r '.tag_name // empty'
}

resolve_image_digest() {
  local ref=$1
  local digest
  if ! digest=$(docker buildx imagetools inspect "${ref}" --format '{{.Manifest.Digest}}' 2>/dev/null); then
    return 1
  fi
  if [[ "${digest}" =~ ^sha256:[0-9a-f]{64}$ ]]; then
    printf '%s\n' "${digest}"
    return 0
  fi
  return 1
}

NEW_MIHOMO_VERSION="${MIHOMO_VERSION}"
NEW_MIHOMO_IMAGE_DIGEST="${MIHOMO_IMAGE_DIGEST}"
NEW_METACUBEXD_VERSION="${METACUBEXD_VERSION}"
NEW_METACUBEXD_SHA256="${METACUBEXD_SHA256}"
NEW_ALPINE_IMAGE_DIGEST="${ALPINE_IMAGE_DIGEST}"

# 1. Check Mihomo upstream release & Docker Hub multi-arch manifest digest.
if latest_mihomo=$(github_latest_tag "MetaCubeX/mihomo") && [[ -n "${latest_mihomo}" ]]; then
  if latest_mihomo_digest=$(resolve_image_digest "docker.io/metacubex/mihomo:${latest_mihomo}"); then
    NEW_MIHOMO_VERSION="${latest_mihomo}"
    NEW_MIHOMO_IMAGE_DIGEST="${latest_mihomo_digest}"
  else
    echo "Warning: docker.io/metacubex/mihomo:${latest_mihomo} digest not available yet; keeping ${MIHOMO_VERSION}" >&2
  fi
else
  echo "Warning: failed to fetch latest MetaCubeX/mihomo release; keeping ${MIHOMO_VERSION}" >&2
fi

# 2. Check MetaCubeXD upstream release & asset SHA-256.
if latest_ui=$(github_latest_tag "MetaCubeX/metacubexd") && [[ -n "${latest_ui}" ]]; then
  if [[ "${latest_ui}" != "${METACUBEXD_VERSION}" ]]; then
    ui_archive="${TMP_DIR}/metacubexd-${latest_ui}.tgz"
    if curl --fail --silent --show-error --location --retry 3 \
      "https://github.com/MetaCubeX/metacubexd/releases/download/${latest_ui}/compressed-dist.tgz" \
      -o "${ui_archive}"; then
      ui_sha256=$(sha256_file "${ui_archive}")
      if [[ "${ui_sha256}" =~ ^[0-9a-f]{64}$ ]]; then
        NEW_METACUBEXD_VERSION="${latest_ui}"
        NEW_METACUBEXD_SHA256="${ui_sha256}"
      else
        echo "Warning: invalid SHA-256 computed for MetaCubeXD ${latest_ui}; keeping ${METACUBEXD_VERSION}" >&2
      fi
    else
      echo "Warning: failed to download MetaCubeXD ${latest_ui} asset; keeping ${METACUBEXD_VERSION}" >&2
    fi
  fi
else
  echo "Warning: failed to fetch latest MetaCubeX/metacubexd release; keeping ${METACUBEXD_VERSION}" >&2
fi

# 3. Check Alpine base image digest for the pinned Alpine minor release.
if latest_alpine_digest=$(resolve_image_digest "docker.io/library/alpine:${ALPINE_TAG}"); then
  NEW_ALPINE_IMAGE_DIGEST="${latest_alpine_digest}"
else
  echo "Warning: failed to resolve docker.io/library/alpine:${ALPINE_TAG} digest; keeping current digest" >&2
fi

changed=false
changes=()

if [[ "${NEW_MIHOMO_VERSION}" != "${MIHOMO_VERSION}" || "${NEW_MIHOMO_IMAGE_DIGEST}" != "${MIHOMO_IMAGE_DIGEST}" ]]; then
  changed=true
  changes+=("Mihomo: ${MIHOMO_VERSION} -> ${NEW_MIHOMO_VERSION}")
fi

if [[ "${NEW_METACUBEXD_VERSION}" != "${METACUBEXD_VERSION}" || "${NEW_METACUBEXD_SHA256}" != "${METACUBEXD_SHA256}" ]]; then
  changed=true
  changes+=("MetaCubeXD: ${METACUBEXD_VERSION} -> ${NEW_METACUBEXD_VERSION}")
fi

if [[ "${NEW_ALPINE_IMAGE_DIGEST}" != "${ALPINE_IMAGE_DIGEST}" ]]; then
  changed=true
  changes+=("Alpine ${ALPINE_TAG}: digest updated")
fi

if [[ "${changed}" == "true" ]]; then
  cat > "${VERSIONS_FILE}" <<EOF
# Upstream inputs for the current project release.
MIHOMO_VERSION=${NEW_MIHOMO_VERSION}
MIHOMO_IMAGE_DIGEST=${NEW_MIHOMO_IMAGE_DIGEST}
METACUBEXD_VERSION=${NEW_METACUBEXD_VERSION}
METACUBEXD_SHA256=${NEW_METACUBEXD_SHA256}
ALPINE_IMAGE_DIGEST=${NEW_ALPINE_IMAGE_DIGEST}
EOF

  if [[ -f "${README_FILE}" ]]; then
    awk -v mihomo="${NEW_MIHOMO_VERSION}" -v ui="${NEW_METACUBEXD_VERSION}" '
      /^- Mihomo `v[^`]+`$/ { print "- Mihomo `" mihomo "`"; next }
      /^- MetaCubeXD `v[^`]+`$/ { print "- MetaCubeXD `" ui "`"; next }
      { print }
    ' "${README_FILE}" > "${TMP_DIR}/README.md"
    mv "${TMP_DIR}/README.md" "${README_FILE}"
  fi

  summary=$(IFS='; '; printf '%s' "${changes[*]}")
  echo "Updated upstream versions: ${summary}"
else
  summary="No upstream updates"
  echo "${summary}"
fi

if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
  {
    echo "changed=${changed}"
    echo "summary=${summary}"
    echo "mihomo_version=${NEW_MIHOMO_VERSION}"
    echo "metacubexd_version=${NEW_METACUBEXD_VERSION}"
  } >> "${GITHUB_OUTPUT}"
fi
