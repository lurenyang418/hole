# Mihomo NAS Docker Distribution

A minimal NAS/server-oriented Docker image bundling upstream
[Mihomo](https://wiki.metacubex.one/en/) with the official
[MetaCubeXD](https://github.com/MetaCubeX/metacubexd) static dashboard. Single
runtime process, no extra web server, no TUN, and no host-network requirement.

```text
application containers -> mihomo:7890 -> Mihomo rules
browser               -> 127.0.0.1:9090/ui/
optional dockerd      -> 127.0.0.1:7890 -> Mihomo
```

## Quick start

1. Edit `examples/mihomo/config.yaml` to set a strong `secret` and add your
   proxies, providers, groups, and rules.
2. Start Mihomo:

```bash
docker compose -f examples/compose.yaml up -d
```

To pin a specific tag instead of `latest`:

```bash
MIHOMO_IMAGE=ghcr.io/lurenyang418/hole:0.1.1 \
  docker compose -f examples/compose.yaml up -d
```

Open `http://127.0.0.1:9090/ui/` (for remote access, place it behind a NAS
HTTPS reverse proxy forwarding to host port `9090` and preserving `/ui/`).

## Usage modes

- **Proxy other containers**: join client containers to the `mihomo-proxy`
  network with `HTTP_PROXY`/`HTTPS_PROXY=http://mihomo:7890`. See
  `examples/app-with-proxy.yaml`:
  ```bash
  export APP_IMAGE=your.registry.example/app:tag
  docker compose -f examples/app-with-proxy.yaml up -d
  ```
- **Host / Docker daemon proxy (optional)**: use
  `examples/compose.host-proxy.yaml` to publish both `7890` and `9090` on
  `127.0.0.1` only, and adapt `examples/docker-daemon-proxy.json.example` into
  `/etc/docker/daemon.json`. Pull or import the Mihomo image first before
  pointing `dockerd` at `127.0.0.1:7890`.

## Security defaults

- Explicit application proxying only (no TUN, `privileged`, `NET_ADMIN`, or
  `host` networking).
- Controller requires the configured Mihomo `secret` and binds to `127.0.0.1`
  by default; do not expose it directly to the public Internet.
- Proxy port `7890` is not published to the LAN in the default example.

## Upstream versions

Pinned in [`versions.env`](versions.env) (multi-arch image digests + SHA-256
verified UI archive):

- Mihomo `v1.19.36`
- MetaCubeXD `v1.281.1`

## License

Repository packaging files are MIT-licensed; redistributed upstream software
follows their respective licenses (Mihomo: GPL-3.0, MetaCubeXD: MIT). See
[`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).
