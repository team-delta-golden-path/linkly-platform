#!/usr/bin/env bash

set -Eeuo pipefail

config="${1:?Service configuration required}"

service=$(jq -er '.service' "$config")

[[ "$service" =~ ^[a-z][a-z0-9-]{2,29}$ ]]

python3 scripts/orchestration.py initialise --config "$config"

record=$(python3 scripts/orchestration.py get --config "$config")

if [[ $(jq -r '.image_status' <<< "$record") == "ready" ]]; then
  exit 0
fi

if [[ $(jq -r '.repository_status' <<< "$record") != "ready" ]]; then
  echo "Repository provisioning is pending for $service."
  exit 0
fi

source_commit=$(jq -er '.expected_commit' <<< "$record")

[[ "$source_commit" =~ ^[a-f0-9]{40}$ ]]

if ! result=$(aws ecr describe-images \
  --repository-name "$service" \
  --image-ids "imageTag=$source_commit" \
  --region eu-west-2 \
  --output json 2>&1); then

  if [[ "$result" == *ImageNotFoundException* ||
        "$result" == *RepositoryNotFoundException* ]]; then
    echo "Image publishing is pending for $service."
    exit 0
  fi

  echo "$result" >&2
  exit 1
fi

digest=$(jq -er '.imageDetails[0].imageDigest' <<< "$result")

bash scripts/verify-image.sh "$service" "$digest" "$source_commit"

python3 scripts/orchestration.py update \
  --config "$config" \
  --component image \
  --status ready \
  --image-digest "$digest" \
  --expected-commit "$source_commit"

echo "Verified image for $service: $digest"