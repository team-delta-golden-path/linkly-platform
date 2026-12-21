#!/usr/bin/env bash

set -Eeuo pipefail

config="${1:?Service configuration required}"

service=$(jq -er '.service' "$config")
environment=$(jq -er '.environment' "$config")

[[ "$service" =~ ^[a-z][a-z0-9-]{2,29}$ ]]
[[ "$environment" == "dev" || "$environment" == "prod" ]]

namespace="$service-$environment"
application="$service-$environment"

record=$(python3 scripts/orchestration.py get --config "$config")

digest=$(jq -er '.image_digest' <<< "$record")

[[ "$digest" =~ ^sha256:[a-f0-9]{64}$ ]]

expected_image="338598051212.dkr.ecr.eu-west-2.amazonaws.com/$service@$digest"
url="https://$service.$environment.delta.tm-ibrahimali.com/healthz"

deadline=$((SECONDS + 300))

while (( SECONDS < deadline )); do
  if app=$(kubectl get application "$application" \
    -n argocd -o json --request-timeout=10s); then

    if jq -e '
      .status.sync.status == "Synced" and
      .status.health.status == "Healthy"
    ' <<< "$app" > /dev/null; then

      if deployment=$(kubectl get deployment "$service" \
        -n "$namespace" -o json --request-timeout=10s); then

        if jq -e --arg image "$expected_image" '
          any(.spec.template.spec.containers[]; .image == $image)
        ' <<< "$deployment" > /dev/null; then

          if kubectl rollout status deployment/"$service" \
            -n "$namespace" --timeout=15s; then

            if curl --fail --silent --show-error \
              --connect-timeout 5 \
              --max-time 10 \
              "$url" > /dev/null; then

              echo "Deployment verified successfully."
              echo "Application: $application"
              echo "Image: $expected_image"
              echo "Health endpoint: $url"

              exit 0
            fi
          fi
        fi
      fi
    fi
  fi

  echo "Waiting for $application to become healthy..."
  sleep 15
done

echo "::error::Deployment verification timed out for $application."

kubectl get application "$application" -n argocd \
  --request-timeout=10s || true

kubectl get pods -n "$namespace" \
  --request-timeout=10s || true

kubectl get events -n "$namespace" \
  --sort-by=.lastTimestamp \
  --request-timeout=10s || true

exit 1