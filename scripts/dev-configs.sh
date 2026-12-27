# Source this in each deployment stage so verification and reporting use the same scope.
shopt -s nullglob
if [[ ${GITHUB_EVENT_NAME:-} == repository_dispatch ]]; then
  if [[ ! ${DISPATCH_SERVICE:-} =~ ^[a-z][a-z0-9-]{2,29}$ ||
        ! ${DISPATCH_DIGEST:-} =~ ^sha256:[a-f0-9]{64}$ ]]; then
    echo "::error::Invalid image-ready payload" >&2
    exit 1
  fi
  config="terraform/services/dev/$DISPATCH_SERVICE.json"
  configs=()
  if [[ -f "$config" ]]; then
    jq -e --arg service "$DISPATCH_SERVICE" '.service == $service' "$config" >/dev/null
    configs=("$config")
  fi
else
  configs=(terraform/services/dev/*.json)
fi
