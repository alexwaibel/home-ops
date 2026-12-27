#!/usr/bin/env bash
set -Eeuo pipefail
export -n BW_SESSION

source "$(dirname "${0}")/lib/common.sh"

export LOG_LEVEL="debug"
export ROOT_DIR="$(git rev-parse --show-toplevel)"

# Nodes can register before Cilium makes them Ready.
function wait_for_nodes() {
    log info "Waiting for a node to register"
    local -r deadline=$((SECONDS + 300))
    local nodes
    until nodes=$(kubectl get nodes -o name --request-timeout=10s) && [[ -n "$nodes" ]]; do
        if (( SECONDS >= deadline )); then
            log error "Timed out waiting for node registration"
        fi
        sleep 5
    done
}

# Create namespaces before installing bootstrap Secrets.
function apply_namespaces() {
    log debug "Applying namespaces"

    local namespace
    for namespace in cert-manager external-secrets flux-system; do
        kubectl apply --server-side -f "${ROOT_DIR}/kubernetes/apps/${namespace}/namespace.yaml"
    done
}

# CRDs to be applied before the helmfile charts are installed
function apply_crds() {
    log debug "Applying CRDs"

    local -r helmfile_file="${ROOT_DIR}/bootstrap/helmfile.d/00-crds.yaml"

    local crds
    if ! crds=$(helmfile --file "${helmfile_file}" template --quiet | yq eval-all --exit-status 'select(.kind == "CustomResourceDefinition")') || [[ -z "${crds}" ]]; then
        log error "Failed to render CRDs from Helmfile" "file=${helmfile_file}"
    fi

    printf '%s\n' "$crds" | kubectl apply --server-side -f -
    printf '%s\n' "$crds" | kubectl wait --for=condition=Established --timeout=2m -f -
    kubectl wait --for=condition=Established --timeout=2m crd/externalsecrets.external-secrets.io
}

# Sync Helm releases
function sync_helm_releases() {
    log debug "Syncing Helm releases"

    local -r helmfile_file="${ROOT_DIR}/bootstrap/helmfile.d/01-apps.yaml"

    if [[ ! -f "${helmfile_file}" ]]; then
        log error "File does not exist" "file=${helmfile_file}"
    fi

    if ! helmfile --file "${helmfile_file}" sync --hide-notes; then
        log error "Failed to sync Helm releases"
    fi

    log info "Helm releases synced successfully"
}

function main() {
    : "${BW_SESSION:?Unlock the Bitwarden vault and export BW_SESSION}"
    check_env KUBECONFIG
    check_cli bw helm helmfile jq kubectl yq

    # Apply resources and Helm releases
    wait_for_nodes
    apply_namespaces
    BW_SESSION="$BW_SESSION" bash "${ROOT_DIR}/scripts/bootstrap-settings.sh"
    BW_SESSION="$BW_SESSION" bash "${ROOT_DIR}/scripts/bootstrap-bitwarden.sh"
    unset BW_SESSION
    apply_crds
    sync_helm_releases

    log info "Waiting for Flux to reconcile cluster-apps"
    kubectl wait -n flux-system fluxinstance.fluxcd.controlplane.io/flux --for=condition=Ready --timeout=10m
    kubectl wait -n flux-system kustomization.kustomize.toolkit.fluxcd.io/cluster-apps \
        --for=create --for=condition=Ready --timeout=10m
    log info "Flux has reconciled cluster-apps; workloads may still be starting"
}

main "$@"
