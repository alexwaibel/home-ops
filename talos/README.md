# Talos Configuration

[topf](https://postfinance.github.io/topf/main/migration-from-talhelper/) uses
`topf.yaml` and a read-only `secrets-provider.sh`. Run `topf` from `talos/`
or use the tasks below. The provider streams the `talsecret.yaml` attachment
from the `home-ops-talos` secure note in your [personal Bitwarden vault](../docs/bitwarden.md)
to `topf`. It cannot create or replace the bundle. Never generate a new
bundle for a running cluster.

Run `bw login` once on a new machine. Run tasks that use `topf` in an
unlocked subshell, for example:

```sh
(
  set -e
  BW_SESSION="$(bw unlock --raw)"
  export BW_SESSION
  trap 'bw lock' EXIT
  bw sync
  task talos:config
  task talos:diff
)
```

Talos and Kubernetes upgrades are done by Tuppr
(`kubernetes/apps/system-upgrade/tuppr`). Renovate bumps those alongside
`talosVersion`/`kubernetesVersion` in `topf.yaml`, which only control rendering.
Apply machine config changes only once nodes run the matching Talos version.

Machine configs are never rendered to disk: `topf` builds them in memory.
A dry-run exits with status 2 when changes are detected; review the diff before applying.
`task talos:apply-node IP=192.168.20.21 DRY_RUN=true` previews a single node.

## talosctl access

Client certificates can't be revoked short of rotating the Talos CA, so only
short-lived ones are kept on disk. `scripts/talosconfig.sh` uses `topf talosconfig`
to issue them directly from the vault bundle without an intermediate admin certificate.

- `task talos:config` mints an `os:reader` config (24h) at `$TALOSCONFIG`.
- `task talos:admin-config` mints an `os:admin` config (1h) under
  `$XDG_RUNTIME_DIR/home-ops/`; export `TALOSCONFIG` to use it.

Override the lifetime with `TTL=…`.
