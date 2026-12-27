#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
REQUESTED_VERSION=${1:-}

if [[ -n "${REQUESTED_VERSION}" ]]; then
  if [[ ! "${REQUESTED_VERSION}" =~ ^v[0-9]+\.[0-9]+\.[0-9]+([.-][0-9A-Za-z.-]+)?$ ]]; then
    echo "Invalid version '${REQUESTED_VERSION}': expected SemVer tag like v0.1.1" >&2
    exit 1
  fi
  if git -C "${ROOT_DIR}" rev-parse -q --verify "refs/tags/${REQUESTED_VERSION}" >/dev/null; then
    echo "Tag '${REQUESTED_VERSION}' already exists" >&2
    exit 1
  fi
  printf '%s\n' "${REQUESTED_VERSION}"
  exit 0
fi

latest_tag=$(
  git -C "${ROOT_DIR}" tag -l 'v*' \
    | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' \
    | sort -V \
    | tail -n 1 \
    || true
)

if [[ -z "${latest_tag}" ]]; then
  printf 'v0.1.0\n'
  exit 0
fi

version_body=${latest_tag#v}
IFS='.' read -r major minor patch <<< "${version_body}"
next_tag="v${major}.${minor}.$((patch + 1))"

if git -C "${ROOT_DIR}" rev-parse -q --verify "refs/tags/${next_tag}" >/dev/null; then
  echo "Computed next tag '${next_tag}' already exists" >&2
  exit 1
fi

printf '%s\n' "${next_tag}"
