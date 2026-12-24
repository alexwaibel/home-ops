#!/usr/bin/env bash
set -Eeuo pipefail
set +x

: "${BW_SESSION:?Unlock the Bitwarden vault and export BW_SESSION}"
item=home-ops-eso
export -n BW_SESSION
kubectl get namespace external-secrets -o name

# Finish the lookup and validation before sending anything to Kubernetes.
manifest=$(
    BW_SESSION="$BW_SESSION" bw get item "$item" --nointeraction |
        jq -es --arg name "$item" '
            select(length == 1) | .[0] |
            select(.name == $name and .organizationId == null and .type == 1) |
            .login.password | select(type == "string" and test("^[^[:space:]]+$")) |
            {
                apiVersion: "v1",
                kind: "Secret",
                metadata: {name: "bitwarden-eso-token", namespace: "external-secrets"},
                data: {token: @base64}
            }
        '
) || {
    echo "Could not load the $item login from your personal Bitwarden vault" >&2
    exit 1
}

printf '%s' "$manifest" |
    kubectl apply --server-side --field-manager=home-ops-bootstrap -f - -o name
