#!/usr/bin/env bash
# Usage: apply.sh init|plan|apply ENVIRONMENT (dev or prod)
# TEAMDELTA-40. Runs one stage of the apply. Unlike plan.sh this FAILS LOUDLY: a real exit code on error,
# and the Terraform error is copied into the job summary so nobody has to scroll the log.
#   init  - terraform init, retried only for temporary errors
#   plan  - saves the plan to a file and writes changes=true|false to GITHUB_OUTPUT
#   apply - applies exactly that saved plan file. Never retried: a failed apply is fixed by a person
set -uo pipefail

stage="${1:-}"
env="${2:-}"

case "$env" in
  dev | prod) ;;
  *)
    echo "Usage: apply.sh init|plan|apply dev|prod" >&2
    exit 2
    ;;
esac

dir="terraform/environments/$env"
tmp="${RUNNER_TEMP:-/tmp}"
summary="${GITHUB_STEP_SUMMARY:-/dev/null}"
output="${GITHUB_OUTPUT:-/dev/stdout}"
plan_file="$tmp/tfplan-$env"

# Copies the Terraform error into the job summary and fails the step.
fail() {
  local what="$1" file="$2" code="$3"
  echo "::error::terraform $what failed for $env (code $code). See the job summary or the log above."
  {
    echo "### Terraform $what failed ($env)"
    echo
    echo '```'
    if grep -q 'Error:' "$file"; then
      grep -E -A 12 'Error:' "$file" | head -n 60
    else
      tail -n 30 "$file"
    fi
    echo '```'
    echo
    if grep -q 'Error acquiring the state lock' "$file"; then
      echo "The state is locked. If no apply is running, a platform engineer needs to clear the stuck lock."
    elif [ "$what" = "apply" ]; then
      echo "AWS may be partly changed. Terraform keeps what it created. Re-run the failed job if the error looks temporary (it plans again and carries on), otherwise fix it with a new reviewed PR."
    fi
  } >> "$summary"
  exit 1
}

case "$stage" in
  init)
    bash scripts/run-with-retry.sh "$tmp/init-$env.txt" terraform -chdir="$dir" init -input=false
    code=$?
    [ "$code" -eq 0 ] || fail init "$tmp/init-$env.txt" "$code"
    ;;

  plan)
    # Locking stays on so a plan never overlaps a hand apply. Exit codes: 0 no changes, 2 changes.
    OK_CODES="0 2" bash scripts/run-with-retry.sh "$tmp/plan-$env.txt" \
      terraform -chdir="$dir" plan -input=false -no-color -lock-timeout=2m -detailed-exitcode -out="$plan_file"
    code=$?
    case "$code" in
      0) echo "changes=false" >> "$output" ;;
      2) echo "changes=true" >> "$output" ;;
      *) fail plan "$tmp/plan-$env.txt" "$code" ;;
    esac
    {
      echo "### Terraform plan ($env)"
      echo
      echo "**$(grep -E '^(Plan:|No changes\.)' "$tmp/plan-$env.txt" | tail -n 1)**"
      echo
      echo "<details><summary>Plan details</summary>"
      echo
      echo '```'
      head -c 50000 "$tmp/plan-$env.txt"
      echo '```'
      echo "</details>"
      echo
    } >> "$summary"
    ;;

  apply)
    if [ ! -f "$plan_file" ]; then
      echo "::error::No saved plan for $env. The plan step must run first."
      exit 1
    fi
    terraform -chdir="$dir" apply -input=false -no-color -lock-timeout=2m "$plan_file" > "$tmp/apply-$env.txt" 2>&1
    code=$?
    cat "$tmp/apply-$env.txt"
    [ "$code" -eq 0 ] || fail apply "$tmp/apply-$env.txt" "$code"
    {
      echo "### Terraform apply ($env)"
      echo
      echo "**$(grep -E '^Apply complete!' "$tmp/apply-$env.txt" | tail -n 1)**"
    } >> "$summary"
    ;;

  *)
    echo "Usage: apply.sh init|plan|apply dev|prod" >&2
    exit 2
    ;;
esac
