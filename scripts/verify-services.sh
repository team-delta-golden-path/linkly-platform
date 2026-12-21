#!/usr/bin/env bash

set -Eeuo pipefail

shopt -s nullglob

failed=0

for config in terraform/services/dev/*.json; do
  record=$(python3 scripts/orchestration.py get --config "$config")

  if [[ $(jq -r '.infrastructure_status' <<< "$record") != "ready" ||
        $(jq -r '.deployment_status' <<< "$record") != "deployed" ||
        $(jq -r '.verification_status' <<< "$record") == "ready" ]]; then
    continue
  fi

  service=$(jq -er '.service' "$config")
  generation=$(jq -er '.infra_generation' <<< "$record")
  attempt=$(jq -er '.deployment_attempt' <<< "$record")

  echo "::group::Verify $service"

  if bash scripts/verify-deployment.sh "$config"; then
    status="ready"
  else
    status="failed"
    failed=1
  fi

  python3 scripts/orchestration.py verify \
    --config "$config" \
    --generation "$generation" \
    --attempt "$attempt" \
    --status "$status"

  echo "::endgroup::"
done

exit "$failed"#!/usr/bin/env bash

set -Eeuo pipefail

shopt -s nullglob

failed=0

for config in terraform/services/dev/*.json; do
  record=$(python3 scripts/orchestration.py get --config "$config")

  if [[ $(jq -r '.infrastructure_status' <<< "$record") != "ready" ||
        $(jq -r '.deployment_status' <<< "$record") != "deployed" ||
        $(jq -r '.verification_status' <<< "$record") == "ready" ]]; then
    continue
  fi

  service=$(jq -er '.service' "$config")
  generation=$(jq -er '.infra_generation' <<< "$record")
  attempt=$(jq -er '.deployment_attempt' <<< "$record")

  echo "::group::Verify $service"

  if bash scripts/verify-deployment.sh "$config"; then
    status="ready"
  else
    status="failed"
    failed=1
  fi

  python3 scripts/orchestration.py verify \
    --config "$config" \
    --generation "$generation" \
    --attempt "$attempt" \
    --status "$status"

  echo "::endgroup::"
done

exit "$failed"