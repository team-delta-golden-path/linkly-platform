#!/usr/bin/env bash
# Validates each Terraform folder. Needs no state and no AWS access.
tmp="${RUNNER_TEMP:-/tmp}"
fail=0

for dir in terraform/environments/dev terraform/environments/prod terraform/bootstrap; do
  echo "::group::validate $dir"
  if bash scripts/run-with-retry.sh "$tmp/init.txt" terraform -chdir="$dir" init -backend=false -input=false; then
    terraform -chdir="$dir" validate || fail=1
  else
    echo "::error::init failed for $dir"
    fail=1
  fi
  echo "::endgroup::"
done

exit "$fail"
