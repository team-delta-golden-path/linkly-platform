#!/usr/bin/env bash
# Usage: run-with-retry.sh OUTPUT_FILE COMMAND [ARGS...]
# Retries a command 3 times (about 10, 30, 90s) only if the failure looks temporary.
# Exit: the command's own code if in OK_CODES (default "0"), 1 permanent failure, 75 temporary failure after retries.

set -uo pipefail

out="$1"
shift
read -r -a delays <<< "${RETRY_DELAYS:-10 30 90}"
read -r -a ok_codes <<< "${OK_CODES:-0}"

# Messages that count as temporary; anything else is permanent.
temporary='timed out|timeout|connection reset|connection refused|temporary failure|TLS handshake|unexpected EOF|status code: (429|500|502|503|504)|RequestLimitExceeded|Throttling|ServiceUnavailable|InternalError|SlowDown'

attempt=0
while true; do
  "$@" > "$out" 2>&1
  code=$?
  cat "$out"

  for ok in "${ok_codes[@]}"; do
    if [ "$code" -eq "$ok" ]; then
      exit "$code"
    fi
  done

  if ! grep -Eiq "$temporary" "$out"; then
    echo "::error::Permanent failure (exit $code). Not retrying."
    exit 1
  fi

  if [ "$attempt" -ge "${#delays[@]}" ]; then
    echo "::error::Still failing after ${#delays[@]} retries. This looks temporary, so re-run the job later."
    exit 75
  fi

  echo "::warning::Temporary failure (exit $code). Retry $((attempt + 1)) of ${#delays[@]} in ${delays[$attempt]}s."
  sleep "${delays[$attempt]}"
  attempt=$((attempt + 1))
done
