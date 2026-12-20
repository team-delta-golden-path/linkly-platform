#!/usr/bin/env bash
set -Eeuo pipefail

config="${1:?Service configuration required}"
gitops="${2:?GitOps directory required}"

service=$(jq -er '.service' "$config")
team=$(jq -er '.team' "$config")
cost_centre=$(jq -er '.costCentre' "$config")
environment=$(jq -er '.environment' "$config")

if [[ "$environment" != "dev" ]]; then
  echo "Only automated dev deployment is supported."
  exit 1
fi

if [[ ! "$service" =~ ^[a-z][a-z0-9-]{2,29}$ ]]; then
  echo "Invalid service name."
  exit 1
fi

python3 scripts/orchestration.py initialise --config "$config"

claim=$(python3 scripts/orchestration.py claim --config "$config")

if [[ $(jq -r '.claimed' <<< "$claim") != "true" ]]; then
  echo "$service is not ready or has already been claimed."
  exit 0
fi

generation=$(jq -er '.infra_generation' <<< "$claim")
attempt=$(jq -er '.deployment_attempt' <<< "$claim")
digest=$(jq -er '.image_digest' <<< "$claim")

registry="338598051212.dkr.ecr.eu-west-2.amazonaws.com"
repository="$registry/$service"
image="$repository@$digest"

python3 scripts/orchestration.py start \
  --config "$config" \
  --generation "$generation" \
  --attempt "$attempt"

report_failure() {
  trap - ERR

  python3 scripts/orchestration.py complete \
    --config "$config" \
    --generation "$generation" \
    --attempt "$attempt" \
    --status failed

  exit 1
}

trap report_failure ERR

cosign verify \
  --certificate-identity-regexp "^https://github.com/team-delta-golden-path/${service}/.github/workflows/[^/]+@refs/heads/main$" \
  --certificate-oidc-issuer "https://token.actions.githubusercontent.com" \
  "$image"

directory="$gitops/$environment/$service"

mkdir -p "$directory"

jq -n \
  --arg team "$team" \
  --arg costCentre "$cost_centre" \
  --arg repository "$repository" \
  --arg digest "$digest" \
  '{
    team: $team,
    costCentre: $costCentre,
    image: {
      repository: $repository,
      digest: $digest
    }
  }' > "$directory/values.yaml"

helm lint "$gitops/gitops/charts/service" \
  --values "$directory/values.yaml" \
  --set service="$service" \
  --set environment="$environment"

git -C "$gitops" add "$environment/$service/values.yaml"

if ! git -C "$gitops" diff --cached --quiet; then
  git -C "$gitops" commit -m "Deploy $service to $environment"
  git -C "$gitops" push origin HEAD:main
fi

python3 scripts/orchestration.py complete \
  --config "$config" \
  --generation "$generation" \
  --attempt "$attempt" \
  --status deployed

trap - ERR

echo "GitOps deployment submitted for $service."