#!/usr/bin/env bash
# Usage: refresh-db-settings.sh GITOPS_DIR
# A rebuilt database gets a new secret, so this copies prod's current DB_HOST and DB_SECRET_ARN into linkly-gitops.
# Only touches services that have a database and are already in prod.
set -euo pipefail
shopt -s nullglob

gitops="${1:?GitOps directory required}"

for config in terraform/services/prod/*.json; do
  service=$(basename "$config" .json)
  values="prod/$service/values.yaml"

  if [ "$(jq '.resources | has("postgres")' "$config")" != "true" ]; then
    continue
  fi

  if [ ! -f "$gitops/$values" ]; then
    echo "$service is not in prod yet. Promote services (prod) adds its settings."
    continue
  fi

  settings=$(aws rds describe-db-instances \
    --db-instance-identifier "$service-prod" \
    --query 'DBInstances[0].{DB_HOST: Endpoint.Address, DB_SECRET_ARN: MasterUserSecret.SecretArn}' \
    --output json)

  if ! jq -e '.DB_HOST and .DB_SECRET_ARN' <<< "$settings" > /dev/null; then
    echo "::error::$service-prod has no address or secret yet"
    exit 1
  fi

  SETTINGS="$settings" yq -i '.env += env(SETTINGS)' "$gitops/$values"
  git -C "$gitops" add "$values"
done

if git -C "$gitops" diff --cached --quiet; then
  echo "Prod database settings are already up to date."
  exit 0
fi

git -C "$gitops" commit -m "Refresh prod database settings"
git -C "$gitops" push origin HEAD:main
