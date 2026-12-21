#!/usr/bin/env bash

set -Eeuo pipefail

service="${1:?Service name required}"
digest="${2:?Image digest required}"
source_commit="${3:?Source commit required}"

[[ "$service" =~ ^[a-z][a-z0-9-]{2,29}$ ]]
[[ "$digest" =~ ^sha256:[a-f0-9]{64}$ ]]
[[ "$source_commit" =~ ^[a-f0-9]{40}$ ]]

registry="338598051212.dkr.ecr.eu-west-2.amazonaws.com"
image="$registry/$service@$digest"

identity="https://github.com/team-delta-golden-path/linkly-workflows/.github/workflows/build.yml@refs/tags/v2.0.3"
issuer="https://token.actions.githubusercontent.com"

verification_args=(
  --certificate-identity "$identity"
  --certificate-oidc-issuer "$issuer"
  --certificate-github-workflow-repository "team-delta-golden-path/$service"
  --certificate-github-workflow-sha "$source_commit"
)

cosign verify "${verification_args[@]}" "$image"

cosign verify-attestation \
  "${verification_args[@]}" \
  --type spdxjson \
  "$image"