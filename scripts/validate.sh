#!/usr/bin/env bash
# Validates each Terraform folder. Needs no state and no AWS access.
tmp="${RUNNER_TEMP:-/tmp}"
fail=0

for dir in terraform/environments/dev terraform/environments/prod terraform/bootstrap terraform/modules/*/; do
  [ -d "$dir" ] || continue
  dir="${dir%/}"
  echo "::group::validate $dir"
  if bash scripts/run-with-retry.sh "$tmp/init.txt" terraform -chdir="$dir" init -backend=false -input=false; then
    terraform -chdir="$dir" validate || fail=1
  else
    echo "::error::init failed for $dir"
    fail=1
  fi
  echo "::endgroup::"
done

# Checks the rest of docs/terraform-standards.md (no count, data.tf, locals.tf, lifecycle rules).
bash scripts/standards.sh || fail=1

exit "$fail"
