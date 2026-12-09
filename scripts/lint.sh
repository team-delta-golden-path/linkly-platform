#!/usr/bin/env bash
# Downloads the tflint rules (retrying temporary failures), then lints every folder.
tmp="${RUNNER_TEMP:-/tmp}"
config="${GITHUB_WORKSPACE:-$PWD}/.tflint.hcl"

bash scripts/run-with-retry.sh "$tmp/tflint-init.txt" tflint --init --config="$config" || exit 1
# Notices and warnings fail too, so the Terraform standard is enforced (docs/terraform-standards.md).
tflint --recursive --config="$config" --format=compact --minimum-failure-severity=notice
