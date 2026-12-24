#!/usr/bin/env bash
set -Eeuo pipefail
set +x

: "${BW_SESSION:?Unlock the Bitwarden vault and export BW_SESSION}"
export -n BW_SESSION
item=home-ops-cluster-settings

manifest=$(
    BW_SESSION="$BW_SESSION" bw get item "$item" --nointeraction |
        jq -es --arg name "$item" '
            def uuid: test("^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$");
            select(length == 1) | .[0] |
            select(.name == $name and .organizationId == null and .type == 2) |
            .notes | fromjson |
            {SECRET_DOMAIN, SECRET_BITWARDEN_ORGANIZATION, SECRET_BITWARDEN_PROJECT} |
            select(all(.[]; type == "string")) |
            select(.SECRET_DOMAIN | test("^[a-zA-Z0-9-]+(\\.[a-zA-Z0-9-]+)+$")) |
            select(.SECRET_BITWARDEN_ORGANIZATION | uuid) |
            select(.SECRET_BITWARDEN_PROJECT | uuid) |
            {
                apiVersion: "v1",
                kind: "Secret",
                metadata: {name: "cluster-settings", namespace: "flux-system"},
                data: map_values(@base64)
            }
        ' 2>/dev/null
) || {
    echo "Could not load a valid $item secure note from your personal Bitwarden vault" >&2
    exit 1
}

printf '%s' "$manifest" |
    kubectl apply --server-side --field-manager=home-ops-bootstrap -f - -o name
