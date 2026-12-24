#!/usr/bin/env bash
# Gets the GitHub App ID and key used to comment on service requests, as step outputs.
set -Eeuo pipefail

credentials=$(aws secretsmanager get-secret-value \
  --secret-id linkly/bootstrap/platform-dispatcher \
  --query SecretString \
  --output text)

app_id=$(jq -er '.app_id' <<< "$credentials")
private_key=$(jq -er '.private_key' <<< "$credentials")

while IFS= read -r line; do
  echo "::add-mask::$line"
done <<< "$private_key"

delimiter=$(openssl rand -hex 16)

{
  echo "app-id=$app_id"
  echo "private-key<<$delimiter"
  echo "$private_key"
  echo "$delimiter"
} >> "$GITHUB_OUTPUT"
