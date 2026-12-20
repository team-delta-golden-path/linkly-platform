#!/usr/bin/env bash
set -Eeuo pipefail

config="${1:?Service configuration required}"
digest="${2:?Image digest required}"
source_commit="${3:?Expected build commit required}"

service=$(jq -er '.service' "$config")

if [[ ! "$service" =~ ^[a-z][a-z0-9-]{2,29}$ ]]; then
  echo "Invalid service name."
  exit 1
fi

if [[ ! "$digest" =~ ^sha256:[a-f0-9]{64}$ ]]; then
  echo "Invalid image digest."
  exit 1
fi

if [[ ! "$source_commit" =~ ^[a-f0-9]{40}$ ]]; then
  echo "Invalid source commit."
  exit 1
fi

registry="338598051212.dkr.ecr.eu-west-2.amazonaws.com"
repository="$registry/$service"
image="$repository@$digest"

identity="https://github.com/team-delta-golden-path/linkly-workflows/.github/workflows/build.yml@refs/tags/v2.0.2"
issuer="https://token.actions.githubusercontent.com"

echo "Verifying image signature for $service."

cosign verify \
  --certificate-identity "$identity" \
  --certificate-oidc-issuer "$issuer" \
  --certificate-github-workflow-repository "team-delta-golden-path/$service" \
  --certificate-github-workflow-sha "$source_commit" \
  "$image"

echo "Verifying SBOM attestation for $service."

cosign verify-attestation \
  --certificate-identity "$identity" \
  --certificate-oidc-issuer "$issuer" \
  --certificate-github-workflow-repository "team-delta-golden-path/$service" \
  --certificate-github-workflow-sha "$source_commit" \
  --type spdxjson \
  "$image"

python3 scripts/orchestration.py initialise \
  --config "$config"

python3 scripts/orchestration.py update \
  --config "$config" \
  --component image \
  --status ready \
  --image-digest "$digest"

echo "Image readiness recorded for $service."