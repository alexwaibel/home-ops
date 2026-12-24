# Bitwarden bootstrap

External Secrets Operator (ESO) reads application credentials from Bitwarden
Secrets Manager. Give its machine account read-only access to the application
project only. Keep the following items in your personal Password Manager vault,
outside that project, with unique names:

- **Login `home-ops-eso`**: the password is the ESO machine account access token.
- **Secure note `home-ops-cluster-settings`**: the notes field is a JSON object
  with three string values: `SECRET_DOMAIN` (DNS domain),
  `SECRET_BITWARDEN_ORGANIZATION` (organization UUID) and
  `SECRET_BITWARDEN_PROJECT` (application project UUID).
- **Secure note `home-ops-talos`**: attach the existing cluster's secrets bundle
  as `talsecret.yaml`. This requires vault attachment support. Do not put the
  bundle in the notes field or grant ESO access to it.

`task bootstrap:apps` creates namespaces and loads both items before installing
Flux. It writes the token to `external-secrets/bitwarden-eso-token` and the
settings to `flux-system/cluster-settings`. Flux substitutes those settings
into each namespace's `cluster-secrets` Secret. The cluster never needs access
to the personal vault.

## Updating credentials or settings

Install the pinned tools with `mise install` and run `bw login` once on a new
machine. Verify the repository's `kubeconfig` targets the intended cluster.
Use a trusted shell; the session can unlock your entire vault.

```sh
(
  set -e
  BW_SESSION="$(bw unlock --raw)"
  export BW_SESSION
  trap 'bw lock' EXIT
  bw sync
  task bootstrap:settings
  task bootstrap:bitwarden
)
```

Run only the task for the item being updated. For token rotation, keep the old
token valid until the store is Ready and all dependent ExternalSecrets have
successfully refreshed **after** the change.

## Recovery

Verify that you can unlock the personal vault without the cluster, including
any second factor. The Talos attachment is required to manage the existing
cluster. Keep an independent encrypted recovery copy if you need to rebuild
while Bitwarden is unavailable. See [Talos configuration](../talos/README.md).
