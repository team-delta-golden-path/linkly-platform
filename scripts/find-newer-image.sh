#!/usr/bin/env bash
# Usage: find-newer-image.sh CONFIG
# If the service has pushed a newer image than the one on record, verifies it and records it for deployment.
set -Eeuo pipefail

config="${1:?Service configuration required}"

service=$(jq -er '.service' "$config")

[[ "$service" =~ ^[a-z][a-z0-9-]{2,29}$ ]]

record=$(python3 scripts/orchestration.py get --config "$config")

if ! jq -e '
  .infrastructure_status == "ready" and
  .repository_status == "ready" and
  .image_status == "ready" and
  (.deployment_status == "pending" or .deployment_status == "deployed")
' <<< "$record" > /dev/null; then
  exit 0
fi

# Service images are tagged with their full commit SHA. Signatures use other tags, so they are left out.
newest=$(aws ecr describe-images \
  --repository-name "$service" \
  --region eu-west-2 \
  --output json |
  jq -c '[
    .imageDetails[]
    | . as $image
    | (.imageTags // [])[]
    | select(test("^[a-f0-9]{40}$"))
    | {commit: ., digest: $image.imageDigest, pushed: $image.imagePushedAt}
  ] | sort_by(.pushed) | last // empty')

if [[ -z "$newest" ]]; then
  exit 0
fi

digest=$(jq -er '.digest' <<< "$newest")
commit=$(jq -er '.commit' <<< "$newest")

if [[ "$digest" == "$(jq -r '.image_digest' <<< "$record")" ]]; then
  exit 0
fi

# A full sweep may see the image while its targeted run is still queued.
if ! bash scripts/verify-image.sh "$service" "$digest" "$commit"; then
  [[ ${GITHUB_EVENT_NAME:-} != repository_dispatch ]] || exit 1
  pushed=$(date -d "$(jq -er '.pushed' <<< "$newest")" +%s)

  if (( $(date +%s) - pushed < 900 )); then
    echo "::warning::$service has a new image that is not fully signed yet. The image-ready run will retry verification."
    exit 0
  fi

  echo "The newest image for $service was pushed over 15 minutes ago and still fails its checks." >&2
  exit 1
fi

python3 scripts/orchestration.py release \
  --config "$config" \
  --image-digest "$digest" \
  --image-commit "$commit"

echo "New image for $service: $digest (commit $commit)"
