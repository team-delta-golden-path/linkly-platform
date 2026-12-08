#!/usr/bin/env bash
# Usage: plan.sh ENVIRONMENT (dev or prod)
# Runs init then plan, retrying temporary failures only. Always exits 0 so the PR comment is posted.
# Writes stage and exitcode to GITHUB_OUTPUT. Codes: 0 no changes, 2 changes, 1 permanent failure, 75 temporary failure.
set +e
env="$1"
dir="terraform/environments/$env"
tmp="${RUNNER_TEMP:-/tmp}"
stage=init

bash scripts/run-with-retry.sh "$tmp/init.txt" terraform -chdir="$dir" init -input=false
code=$?

if [ "$code" -eq 0 ]; then
  stage=plan
  # -lock=false so a PR plan never holds the state lock.
  OK_CODES="0 2" bash scripts/run-with-retry.sh "$tmp/plan.txt" \
    terraform -chdir="$dir" plan -input=false -lock=false -no-color -detailed-exitcode
  code=$?
else
  cp "$tmp/init.txt" "$tmp/plan.txt"
fi

{
  echo "stage=$stage"
  echo "exitcode=$code"
} >> "${GITHUB_OUTPUT:-/dev/stdout}"
exit 0
