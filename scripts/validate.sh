#!/usr/bin/env bash
# Validates each Terraform folder. Needs no state and no AWS access.

tmp="${RUNNER_TEMP:-/tmp}"
fail=0

# Validate declarative service configurations.
echo "::group::Validate service configurations"

if ! python3 scripts/validate-service-configs.py; then
  echo "::error::Service configuration validation failed."
  echo "::endgroup::"
  exit 1
fi

echo "::endgroup::"

echo "::group::Package Lambda dispatcher"

if ! bash scripts/package-dispatcher.sh; then
  echo "::error::Lambda packaging failed."
  echo "::endgroup::"
  exit 1
fi

echo "::endgroup::"

for dir in terraform/environments/dev terraform/environments/prod terraform/bootstrap terraform/repositories terraform/modules/*/; do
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

# Checks the rest of docs/terraform-standards.md.
bash scripts/standards.sh || fail=1

exit "$fail"