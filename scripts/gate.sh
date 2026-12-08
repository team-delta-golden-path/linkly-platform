#!/usr/bin/env bash
# Pass/fail gates for the workflow. Usage: gate.sh checks|plan|summary
set -euo pipefail

case "${1:-}" in
  checks)
    # Fails if fmt, validate, TFLint or Checkov did not succeed.
    fail=0
    for result in "${FMT:-}" "${VALIDATE:-}" "${TFLINT:-}" "${CHECKOV:-}"; do
      [ "$result" = "success" ] || fail=1
    done
    exit "$fail"
    ;;
  plan)
    # Exit code 0 (no changes) and 2 (changes) are both a good plan. Anything else failed.
    case "${CODE:-}" in
      0 | 2) exit 0 ;;
    esac
    echo "::error::terraform ${STAGE:-plan} failed for ${ENVIRONMENT:-unknown} (code ${CODE:-none}). See the PR comment or the log above."
    exit 1
    ;;
  summary)
    echo "checks: ${CHECKS:-}"
    echo "plan:   ${PLAN:-}"
    if [ "${CHECKS:-}" != "success" ]; then
      echo "::error::The checks job did not pass."
      exit 1
    fi
    if [ "${PLAN:-}" != "success" ]; then
      echo "::error::A plan job did not pass."
      exit 1
    fi
    ;;
  *)
    echo "Usage: gate.sh checks|plan|summary" >&2
    exit 2
    ;;
esac
