#!/usr/bin/env bash
# Waits for each service in SERVICES to answer in prod. A slow one only warns.
set -Eeuo pipefail

for service in ${SERVICES:?SERVICES is required}; do
  curl --fail --silent --output /dev/null --max-time 10 \
    --retry 20 --retry-delay 15 --retry-all-errors \
    "https://$service.delta.tm-ibrahimali.com/healthz" ||
    echo "::warning::$service is not answering in prod yet"
done
