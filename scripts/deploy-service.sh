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
source_commit=$(jq -er '.image_commit // .expected_commit' <<< "$claim")

registry="338598051212.dkr.ecr.eu-west-2.amazonaws.com"
repository="$registry/$service"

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

bash scripts/verify-image.sh "$service" "$digest" "$source_commit"

# Database settings come from AWS, so nobody has to type them in.
settings='{}'

if jq -e '.resources.postgres' "$config" > /dev/null; then
  settings=$(aws rds describe-db-instances \
    --db-instance-identifier "$service-$environment" \
    --query 'DBInstances[0].{DB_HOST: Endpoint.Address, DB_SECRET_ARN: MasterUserSecret.SecretArn}' \
    --output json)

  jq -e '.DB_HOST and .DB_SECRET_ARN' <<< "$settings" > /dev/null
fi

directory="$gitops/$environment/$service"

values="$directory/values.yaml"
platform_values=$(jq -n \
  --arg team "$team" \
  --arg costCentre "$cost_centre" \
  --arg repository "$repository" \
  --arg digest "$digest" \
  --argjson settings "$settings" \
  '{
    team: $team,
    costCentre: $costCentre,
    image: {
      repository: $repository,
      digest: $digest
    },
    env: $settings
  }')

# Settings a team added by hand are kept. Only the values the platform owns are changed.
if [[ -f "$values" ]]; then
  VALUES="$platform_values" yq -i -P '. *= env(VALUES)' "$values"
else
  mkdir -p "$directory"
  echo "$platform_values" > "$values"
fi

helm lint "$gitops/gitops/charts/service" \
  --values "$values" \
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