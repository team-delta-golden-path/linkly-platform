#!/usr/bin/env bash
# Usage: apply.sh latest|dev-first|init|plan|apply ENVIRONMENT (dev or prod)
# TEAMDELTA-40. Runs one stage of the apply. Unlike plan.sh this FAILS LOUDLY: a real exit code on error,
# and the Terraform error is copied into the job summary so nobody has to scroll the log.
#   latest - is this run for the newest commit on main? Writes latest=true|false. Asked at the start of every job
#            attempt, so a re-run of an old run cannot apply old code over newer changes
#   dev-first - prod only. Stops unless the latest dev apply succeeded and no Terraform code has changed since it.
#            Writes dev_sha=<the commit dev was applied from>
#   init  - terraform init, retried only for temporary errors
#   plan  - saves the plan to a file and writes changes=true|false to GITHUB_OUTPUT. Anything after ENVIRONMENT is
#           passed to terraform plan, for example -target (used by recover-tailscale-router.yml)
#   apply - applies exactly that saved plan file. Never retried: a failed apply is fixed by a person
set -uo pipefail

stage="${1:-}"
env="${2:-}"
plan_args=("${@:3}")

case "$env" in
  dev | prod)
    dir="terraform/environments/$env"
    ;;
  repositories)
    dir="terraform/repositories"
    ;;
  *)
    echo "Usage: apply.sh latest|dev-first|init|plan|apply dev|prod|repositories" >&2
    exit 2
    ;;
esac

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
      echo "Resources may be partly changed. Terraform keeps what it created in state. Re-run the failed job if the error looks temporary (it plans again and carries on), otherwise fix it with a new reviewed PR."
    fi
  } >> "$summary"
  exit 1
}

case "$stage" in
  latest)
    if [ "${GITHUB_REF:-}" != "refs/heads/main" ]; then
      echo "::error::Apply only runs from main (this run is on ${GITHUB_REF:-unknown}). The AWS role only trusts main."
      exit 1
    fi
    tip=$(gh api "repos/${GITHUB_REPOSITORY}/commits/main" --jq .sha) || {
      echo "::error::Could not read the latest commit on main."
      exit 1
    }
    if [ "$tip" = "${GITHUB_SHA:-}" ]; then
      echo "latest=true" >> "$output"
    else
      echo "latest=false" >> "$output"
      echo "::notice::Not applying $env. ${GITHUB_SHA:-unknown} is not the latest commit on main ($tip), so a newer run covers it."
      {
        echo "### Skipped ($env)"
        echo
        echo "This run is for an older commit than the latest on main, so nothing was applied. A newer run covers it."
      } >> "$summary"
    fi
    ;;

  dev-first)
    if [ "$env" != "prod" ]; then
      echo "::error::dev-first only applies to prod."
      exit 2
    fi
    repo="${GITHUB_REPOSITORY:-}"
    # Stops the run and tells the engineer what to do about it.
    block() {
      echo "::error::Not applying prod. $1"
      {
        echo "### Blocked (prod)"
        echo
        echo "$1"
        echo
        echo "$2"
      } >> "$summary"
      exit 1
    }

    latest_dev=$(gh api "repos/$repo/actions/workflows/terraform-apply-dev.yml/runs?branch=main&per_page=1" \
      --jq '.workflow_runs[0] // empty | [.status, (.conclusion // "none"), .head_sha, .html_url] | @tsv') || {
      echo "::error::Could not read the dev apply runs."
      exit 1
    }
    [ -n "$latest_dev" ] || block "The dev apply has not run yet, so dev has not had this code." "Merge to main (or run Terraform apply (dev)) and check dev first."
    IFS=$'\t' read -r dev_status dev_conclusion dev_sha dev_url <<< "$latest_dev"

    [ "$dev_status" = "completed" ] || block "The latest dev apply is still running ($dev_url)." "Wait for it to finish, check dev, then run this again."
    [ "$dev_conclusion" = "success" ] || block "The latest dev apply did not succeed (it ended as $dev_conclusion, $dev_url)." "Fix dev first. Prod only gets code that dev has had."

    # Any Terraform code that changed after the commit dev was applied from has not been through dev yet.
    compare=$(mktemp)
    gh api --paginate "repos/$repo/compare/$dev_sha...${GITHUB_SHA:-}?per_page=100" --jq '.files[].filename' > "$compare" || {
      echo "::error::Could not compare $dev_sha with ${GITHUB_SHA:-unknown}."
      exit 1
    }
    changed=$(grep -E '^terraform/' "$compare" | grep -v -E '^terraform/bootstrap/' | head -n 5)
    [ -z "$changed" ] || block "Terraform code has changed since dev was last applied (from ${dev_sha:0:7}). For example: $(echo "$changed" | head -n 1)" "Wait for the dev apply of the latest merge, check dev, then run this again."

    echo "dev_sha=$dev_sha" >> "$output"
    {
      echo "### Dev check passed (prod)"
      echo
      echo "Dev was applied successfully from \`${dev_sha:0:7}\` ($dev_url) and no Terraform code has changed since."
    } >> "$summary"
    ;;

  init)
    bash scripts/run-with-retry.sh "$tmp/init-$env.txt" terraform -chdir="$dir" init -input=false
    code=$?
    [ "$code" -eq 0 ] || fail init "$tmp/init-$env.txt" "$code"
    ;;

  plan)
    # Locking stays on so a plan never overlaps a hand apply. Exit codes: 0 no changes, 2 changes.
    OK_CODES="0 2" bash scripts/run-with-retry.sh "$tmp/plan-$env.txt" \
      terraform -chdir="$dir" plan -input=false -no-color -lock-timeout=2m -detailed-exitcode -out="$plan_file" "${plan_args[@]}"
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
    echo "Usage: apply.sh latest|dev-first|init|plan|apply dev|prod|repositories" >&2
    exit 2
    ;;
esac