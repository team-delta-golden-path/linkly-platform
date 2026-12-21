#!/usr/bin/env bash
# Usage: plan.sh TARGET (dev, prod or repositories)
# Runs init then plan, retrying temporary failures only.
# Always exits 0 so the PR comment is posted.
# Writes stage and exitcode to GITHUB_OUTPUT.

set +e

env="$1"
tmp="${RUNNER_TEMP:-/tmp}"
stage=init

case "$env" in
  dev|prod)
    dir="terraform/environments/$env"
    ;;
  repositories)
    dir="terraform/repositories"
    ;;
  *)
    echo "Invalid Terraform target: $env" > "$tmp/plan.txt"
    {
      echo "stage=init"
      echo "exitcode=1"
    } >> "${GITHUB_OUTPUT:-/dev/stdout}"
    exit 0
    ;;
esac

bash scripts/run-with-retry.sh "$tmp/init.txt" \
  terraform -chdir="$dir" init -input=false

code=$?

if [ "$code" -eq 0 ]; then
  stage=plan

  OK_CODES="0 2" bash scripts/run-with-retry.sh "$tmp/plan.txt" \
    terraform -chdir="$dir" plan \
    -input=false \
    -lock=false \
    -no-color \
    -detailed-exitcode

  code=$?
else
  cp "$tmp/init.txt" "$tmp/plan.txt"
fi

{
  echo "stage=$stage"
  echo "exitcode=$code"
} >> "${GITHUB_OUTPUT:-/dev/stdout}"

exit 0