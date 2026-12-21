#!/usr/bin/env bash
set -euo pipefail

action="${1:?Action required}"
environment="${2:?Environment required}"

case "$environment" in
  dev|prod) ;;
  *) exit 1 ;;
esac

snapshot="${RUNNER_TEMP:-/tmp}/orchestration-${environment}.tsv"

shopt -s nullglob

case "$action" in
  prepare)
    : > "$snapshot"

    for config in terraform/services/"$environment"/*.json; do
      python3 scripts/orchestration.py initialise --config "$config"

      record=$(python3 scripts/orchestration.py get --config "$config")
      generation=$(jq -er '.infra_generation' <<< "$record")
      status=$(jq -er '.infrastructure_status' <<< "$record")

      if [[ "$status" == "destroying" ]]; then
        echo "Infrastructure destruction requires reconciliation."
        exit 1
      fi

      printf '%s\t%s\n' "$config" "$generation" >> "$snapshot"
    done
    ;;

  ready)
    while IFS=$'\t' read -r config generation; do
      python3 scripts/orchestration.py update \
        --config "$config" \
        --component infrastructure \
        --status ready \
        --generation "$generation"
    done < "$snapshot"
    ;;

  invalidate)
    : > "$snapshot"

    for config in terraform/services/"$environment"/*.json; do
      python3 scripts/orchestration.py initialise --config "$config"

      record=$(python3 scripts/orchestration.py get --config "$config")
      generation=$(jq -er '.infra_generation' <<< "$record")
      status=$(jq -er '.infrastructure_status' <<< "$record")

      if [[ "$status" != "destroying" ]]; then
        record=$(python3 scripts/orchestration.py invalidate \
          --config "$config" \
          --generation "$generation")

        generation=$(jq -er '.infra_generation' <<< "$record")
      fi

      printf '%s\t%s\n' "$config" "$generation" >> "$snapshot"
    done
    ;;

  reset)
    while IFS=$'\t' read -r config generation; do
      python3 scripts/orchestration.py reset \
        --config "$config" \
        --generation "$generation"
    done < "$snapshot"
    ;;

  *)
    echo "Usage: $0 prepare|ready|invalidate|reset dev|prod"
    exit 1
    ;;
esac