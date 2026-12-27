# AGENTS.md

Guidance for coding agents and maintainers working in this repository.

## Project scope

This repository packages upstream `metacubex/mihomo` with the official
`MetaCubeX/metacubexd` static dashboard into a minimal multi-arch
(`linux/amd64`, `linux/arm64`) Docker image published to
`ghcr.io/lurenyang418/hole`.

Non-goals:
- Do not fork Mihomo or add extra runtime processes (no nginx, Caddy, Node.js,
  or supervisor).
- Do not introduce TUN, TPROXY, REDIR, `privileged`, `NET_ADMIN`, host
  networking, or host route mutation into the default image or examples.

## Repository layout

- `Dockerfile`: Multi-stage build (Alpine extracts and SHA-256 verifies
  MetaCubeXD; final stage is `metacubex/mihomo` with `SAFE_PATHS=/usr/share/mihomo/ui`).
- `versions.env`: Single source of truth for pinned upstream versions,
  multi-arch manifest digests, and MetaCubeXD archive SHA-256.
- `scripts/build.sh`: Unified `docker buildx build` entrypoint reading
  `versions.env` and injecting OCI labels.
- `scripts/validate-all.sh`: Full validation suite shared by CI and auto-release
  (`bash -n`, `amd64` build, UI check, config check, smoke test, Compose
  validation + port-exposure assertions, `arm64` build).
- `scripts/verify-ui.sh`, `scripts/validate-config.sh`, `scripts/smoke-test.sh`:
  Individual image verification scripts.
- `scripts/update-versions.sh`: Checks upstream GitHub releases (Mihomo,
  MetaCubeXD) and Docker Hub multi-arch digests (Mihomo, Alpine `3.22`),
  updating `versions.env` and `README.md`.
- `scripts/next-version.sh`: Computes the next SemVer patch tag (`vX.Y.Z`) or
  validates a requested tag.
- `examples/`: Reference Compose files, Docker daemon proxy template, and
  minimal Mihomo config.
- `.github/workflows/`:
  - `ci.yml`: Runs `scripts/validate-all.sh` on PRs and pushes to `main`.
  - `auto-release.yml`: Weekly (Monday 03:00 UTC) and `workflow_dispatch`
    pipeline that checks upstream updates, runs `scripts/validate-all.sh`,
    commits updated `versions.env`/`README.md` to `main`, pushes the next tag,
    and invokes `release.yml`.
  - `release.yml`: Reusable (`workflow_call`) and `v*` tag-triggered workflow
    that publishes multi-arch images to GHCR and creates a GitHub Release.
  - `dependabot-automerge.yml`: Enables squash auto-merge for Dependabot PRs
    after `CI` succeeds.

## Key invariants

- **Reproducible pins**: Never change a version tag in `versions.env` without
  updating its corresponding digest or SHA-256 in the same edit.
- **`README.md` version lines**: `scripts/update-versions.sh` syncs the two
  bullet lines matching `^- Mihomo \`v[^`]+\`$` and
  `^- MetaCubeXD \`v[^`]+\`$`. Keep those exact line formats in `README.md`.
- **Safe port defaults**: `ci.yml` / `validate-all.sh` enforce that
  `examples/compose.yaml` does not publish port `7890` and
  `examples/compose.host-proxy.yaml` publishes `7890` only on `127.0.0.1`.
- **UI path safety**: The image must keep `ENV SAFE_PATHS=/usr/share/mihomo/ui`
  and place `index.html` under `/usr/share/mihomo/ui/`.
- **No secrets in git**: Keep `examples/mihomo/config.yaml` using only the
  placeholder secret (`CHANGE_ME_TO_A_LONG_RANDOM_SECRET`) expected by
  `scripts/smoke-test.sh`.

## Common commands

```bash
# Syntax check all scripts
bash -n scripts/*.sh

# Build local linux/amd64 image
./scripts/build.sh

# Run full validation suite (requires Docker with buildx + QEMU for arm64)
./scripts/validate-all.sh

# Check for upstream updates locally
./scripts/update-versions.sh

# Preview next release tag
./scripts/next-version.sh
```

## Release guidelines

- Routine code, script, or doc pushes to `main` only run `CI` and do not cut a
  release tag.
- Upstream updates are released automatically by `Auto Release` (weekly) with
  no PR required, only after `scripts/validate-all.sh` passes.
- To release immediately after changing `Dockerfile` or packaging files, run
  `Auto Release` via `workflow_dispatch` with `force_release: true` (and an
  optional `version`), or push a `v*` tag directly.
