#!/usr/bin/env bash
set -Eeuo pipefail
set +x

# topf runs this from talos/. Never generate or overwrite a recovery bundle.
if [[ $# != 3 || $1 != secrets || $2 != get || $3 != kubernetes ]]; then
    echo "Only secrets get kubernetes is supported" >&2
    exit 1
fi

: "${BW_SESSION:?Unlock the Bitwarden vault and export BW_SESSION}"
export -n BW_SESSION
item=home-ops-talos
id="$(
    BW_SESSION="$BW_SESSION" bw get item "$item" --nointeraction |
        jq -er --arg name "$item" '
            select(.name == $name and .organizationId == null and .type == 2) |
            select([.attachments[]? | select(.fileName == "talsecret.yaml")] | length == 1) |
            .id | select(type == "string" and length > 0)
        '
)" || {
    echo "Expected a personal $item secure note with one talsecret.yaml attachment" >&2
    exit 1
}

export BW_SESSION
exec bw get attachment talsecret.yaml --itemid "$id" --raw --nointeraction
