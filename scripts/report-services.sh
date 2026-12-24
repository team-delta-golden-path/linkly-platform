#!/usr/bin/env bash

set -Eeuo pipefail

shopt -s nullglob

repository="team-delta-golden-path/linkly-golden-path"
marker="<!-- linkly-deployment-status:dev -->"
workflow_url="$GITHUB_SERVER_URL/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID"

failed=0

# Where the dashboard is and how to open it. Grafana has no public address.
dashboard_help() {
  local uid="$1-$2"

  cat <<EOF
Dashboard: \`/d/$uid\`. Grafana is internal, so turn Tailscale on and run:

\`\`\`bash
aws eks update-kubeconfig --name linkly-eks-$2 --region eu-west-2
kubectl -n monitoring port-forward svc/kube-prometheus-stack-grafana 3000:80
\`\`\`

Then open http://localhost:3000/d/$uid and sign in. No access? Ask the platform team.
EOF
}

for config in terraform/services/dev/*.json; do
  service=$(jq -er '.service' "$config")
  issue=$(jq -er '.request.issue' "$config")
  environment=$(jq -er '.environment' "$config")

  [[ "$issue" =~ ^[1-9][0-9]*$ ]]

  if ! record=$(python3 scripts/orchestration.py get --config "$config"); then
    echo "::warning::Unable to retrieve orchestration state for $service"
    failed=1
    continue
  fi

  infrastructure=$(jq -r '.infrastructure_status' <<< "$record")
  repo_status=$(jq -r '.repository_status' <<< "$record")
  image_status=$(jq -r '.image_status' <<< "$record")
  deployment=$(jq -r '.deployment_status' <<< "$record")
  verification=$(jq -r '.verification_status' <<< "$record")

  repository_url=$(jq -r '.repository_url // "Pending"' <<< "$record")
  digest=$(jq -r '.image_digest // "Pending"' <<< "$record")

  application_url="https://$service.$environment.delta.tm-ibrahimali.com"

  if [[ "$verification" == "ready" ]]; then
    summary="Deployment completed and verified successfully."
    next_step="Service is ready for production promotion."
  elif [[ "$deployment" == "failed" || "$verification" == "failed" ]]; then
    summary="Deployment requires attention."
    next_step="Review the workflow logs and contact the platform team."
  elif [[ "$deployment" == "deployed" ]]; then
    summary="GitOps configuration submitted. Health verification is pending."
    next_step="Wait for deployment verification."
  else
    summary="Service provisioning is in progress."
    next_step="Wait for the remaining provisioning stages."
  fi

  dashboard=""

  if [[ "$verification" == "ready" ]]; then
    dashboard=$(printf '\n### Dashboard (%s)\n\n%s' "$environment" "$(dashboard_help "$service" "$environment")")
  fi

  production=""
  prod_values="gitops-repository/prod/$service/values.yaml"

  # Only shown once the service has been promoted and prod answers.
  if [[ -f "$prod_values" && $(yq '.image.digest' "$prod_values") != "null" ]] &&
    curl --fail --silent --output /dev/null --max-time 10 "https://$service.delta.tm-ibrahimali.com/healthz"; then
    next_step="None. The service has been promoted to prod."
    production=$(printf '\n### Production\n\n- **Application URL:** https://%s.delta.tm-ibrahimali.com\n\n%s' \
      "$service" "$(dashboard_help "$service" prod)")
  fi

  body=$(cat <<EOF
$marker

## Linkly deployment status — $environment

**$summary**

| Stage | Status |
| --- | --- |
| Infrastructure | $infrastructure |
| Repository | $repo_status |
| Container image | $image_status |
| GitOps deployment | $deployment |
| Health verification | $verification |

### Service details

- **Service:** $service
- **Environment:** $environment
- **Repository:** $repository_url
- **Application URL:** $application_url
- **Image digest:** \`$digest\`
$dashboard
$production

### Next step

$next_step

[View workflow logs]($workflow_url)
EOF
)

  if ! comments=$(gh api --paginate --slurp \
    "repos/$repository/issues/$issue/comments?per_page=100"); then
    failed=1
    continue
  fi

  comment_id=$(jq -r --arg marker "$marker" '
    [
      .[][] |
      select(.user.login == "linkly-platform-dispatcher[bot]") |
      select(.body | startswith($marker))
    ] |
    first |
    .id // empty
  ' <<< "$comments")

  if [[ -n "$comment_id" ]]; then
    if ! gh api \
      --method PATCH \
      "repos/$repository/issues/comments/$comment_id" \
      -f body="$body" > /dev/null; then
      failed=1
      continue
    fi
  else
    if ! gh api \
      --method POST \
      "repos/$repository/issues/$issue/comments" \
      -f body="$body" > /dev/null; then
      failed=1
      continue
    fi
  fi

  echo "Updated deployment status for $service on issue #$issue."
done

exit "$failed"