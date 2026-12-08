#!/usr/bin/env bash
# Installs a pinned TFLint release after checking its checksum. Needs TFLINT_VERSION.
set -euo pipefail

version="${TFLINT_VERSION:?TFLINT_VERSION is required}"
tmp="${RUNNER_TEMP:-/tmp}"
base="https://github.com/terraform-linters/tflint/releases/download/${version}"

curl -sSfL -o "$tmp/tflint.zip" "$base/tflint_linux_amd64.zip"
curl -sSfL -o "$tmp/checksums.txt" "$base/checksums.txt"
(cd "$tmp" && grep ' tflint_linux_amd64.zip$' checksums.txt | sed 's/tflint_linux_amd64.zip/tflint.zip/' | sha256sum -c -)

mkdir -p "$tmp/bin"
unzip -q -o "$tmp/tflint.zip" -d "$tmp/bin"
echo "$tmp/bin" >> "${GITHUB_PATH:-/dev/null}"
