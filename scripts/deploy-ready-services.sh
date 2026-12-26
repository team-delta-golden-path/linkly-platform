#!/usr/bin/env bash
# Usage: deploy-ready-services.sh GITOPS_DIR
# Deploys every dev service that is ready: new ones, ones with a newer image, and ones whose last deploy failed.
# One broken service never stops the others. The names of failed services go to the step output "failed".
set -Eeuo pipefail
shopt -s nullglob

gitops="${1:?GitOps directory required}"
failed=()

# "if" switches off set -e inside functions, so every step returns by hand.
deploy() {
  local config="$1" record

  python3 scripts/orchestration.py initialise --config "$config" || return 1
  python3 scripts/orchestration.py retry --config "$config" || return 1
  record=$(python3 scripts/orchestration.py get --config "$config") || return 1

  if [[ $(jq -r '.repository_status' <<< "$record") != "ready" ]]; then
    return 0
  fi

  if ! bash scripts/image-ready.sh "$config"; then
    echo "::warning::Image verification has not succeeded for $config"
    return 0
  fi

  # A newer image that fails its checks never ships, and the running version stays up.
  bash scripts/find-newer-image.sh "$config" || return 1

  record=$(python3 scripts/orchestration.py get --config "$config") || return 1

  if [[ $(jq -r '.infrastructure_status' <<< "$record") != "ready" ||
        $(jq -r '.image_status' <<< "$record") != "ready" ||
        $(jq -r '.deployment_status' <<< "$record") != "pending" ]]; then
    return 0
  fi

  bash scripts/deploy-service.sh "$config" "$gitops"
}

for config in terraform/services/dev/*.json; do
  service=$(basename "$config" .json)

  if ! deploy "$config"; then
    echo "::error::$service was not deployed. Fix the cause above, then run Deploy services (dev) again to retry."
    failed+=("$service")
  fi
done

echo "failed=${failed[*]:-}" >> "${GITHUB_OUTPUT:-/dev/stdout}"
