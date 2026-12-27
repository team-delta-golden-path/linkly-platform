#!/usr/bin/env bash
# Usage: deploy-ready-services.sh GITOPS_DIR
# Image events target one service. Manual and infrastructure runs reconcile all services.
# One broken service never stops the others. The names of failed services go to the step output "failed".
set -Eeuo pipefail
source scripts/dev-configs.sh

gitops="${1:?GitOps directory required}"
failed=()

# "if" switches off set -e inside functions, so every step returns by hand.
deploy() {
  local config="$1" record

  python3 scripts/orchestration.py initialise --config "$config" || return 1
  python3 scripts/orchestration.py retry --config "$config" || return 1
  record=$(python3 scripts/orchestration.py get --config "$config") || return 1

  # A fast build can finish between the initial git push and the repository state update.
  if [[ ${GITHUB_EVENT_NAME:-} == repository_dispatch ]]; then
    for delay in 5 10 20 40; do
      if jq -e '.repository_status == "ready"' <<< "$record" >/dev/null; then
        break
      fi
      sleep "$delay"
      record=$(python3 scripts/orchestration.py get --config "$config") || return 1
    done
    if ! jq -e '.repository_status == "ready"' <<< "$record" >/dev/null; then
      echo "::error::Repository still pending for $config. Retry after repository setup."
      return 1
    fi
    if jq -e --arg digest "$DISPATCH_DIGEST" '
      .image_digest == $digest and .deployment_status == "deployed" and .verification_status == "ready"
    ' <<< "$record" >/dev/null; then
      return 0
    fi
  fi

  if [[ $(jq -r '.repository_status' <<< "$record") != "ready" ]]; then
    return 0
  fi

  if ! bash scripts/image-ready.sh "$config"; then
    [[ ${GITHUB_EVENT_NAME:-} != repository_dispatch ]] || return 1
    echo "::warning::Image verification has not succeeded for $config"
    return 0
  fi

  # A newer image that fails its checks never ships, and the running version stays up.
  bash scripts/find-newer-image.sh "$config" || return 1

  record=$(python3 scripts/orchestration.py get --config "$config") || return 1

  if [[ ${GITHUB_EVENT_NAME:-} == repository_dispatch ]] &&
    ! jq -e '.image_status == "ready"' <<< "$record" >/dev/null; then
    echo "::error::Expected image is still unavailable for $config. Retry after publication."
    return 1
  fi

  if [[ $(jq -r '.infrastructure_status' <<< "$record") != "ready" ||
        $(jq -r '.image_status' <<< "$record") != "ready" ||
        $(jq -r '.deployment_status' <<< "$record") != "pending" ]]; then
    return 0
  fi

  bash scripts/deploy-service.sh "$config" "$gitops"
}

for config in "${configs[@]}"; do
  service=$(basename "$config" .json)

  if ! deploy "$config"; then
    echo "::error::$service was not deployed. Fix the cause above, then run Deploy services (dev) again to retry."
    failed+=("$service")
  fi
done

echo "failed=${failed[*]:-}" >> "${GITHUB_OUTPUT:-/dev/stdout}"
