#!/usr/bin/env bash
# Downloads the tflint rules (retrying temporary failures), then lints every folder.
tmp="${RUNNER_TEMP:-/tmp}"
config="${GITHUB_WORKSPACE:-$PWD}/.tflint.hcl"

bash scripts/run-with-retry.sh "$tmp/tflint-init.txt" tflint --init --config="$config" || exit 1
# TODO(missing: module version constraints): warnings do not block until the module owner adds them
tflint --recursive --config="$config" --format=compact --minimum-failure-severity=error
