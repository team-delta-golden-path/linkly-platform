#!/usr/bin/env bash
# Pass/fail gates for the workflow. Usage: gate.sh plan|summary
set -euo pipefail

case "${1:-}" in
  plan)
    # Exit code 0 (no changes) and 2 (changes) are both a good plan. Anything else failed.
    case "${CODE:-}" in
      0 | 2) exit 0 ;;
    esac
    echo "::error::terraform ${STAGE:-plan} failed for ${ENVIRONMENT:-unknown} (code ${CODE:-none}). See the PR comment or the log above."
    exit 1
    ;;
  summary)
    # Every job must have succeeded. A skipped job (for example the plan after a failed check) counts as a failure.
    fail=0
    for job in FMT VALIDATE TFLINT CHECKOV PLAN; do
      result="${!job:-}"
      echo "${job}: ${result}"
      [ "$result" = "success" ] || fail=1
    done
    [ "$fail" -eq 0 ] || echo "::error::At least one job did not pass. See the table in the PR comment."
    exit "$fail"
    ;;
  *)
    echo "Usage: gate.sh plan|summary" >&2
    exit 2
    ;;
esac
