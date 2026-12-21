#!/usr/bin/env bash

set -euo pipefail

directory="terraform/bootstrap/modules/platform-dispatcher"

rm -rf "$directory/build"

mkdir -p "$directory/build"

python3 -m pip install \
  --platform manylinux2014_x86_64 \
  --implementation cp \
  --python-version 3.12 \
  --only-binary=:all: \
  --target "$directory/build" \
  -r "$directory/lambda/requirements.txt"

cp "$directory/lambda/handler.py" "$directory/build/"