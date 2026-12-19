#!/usr/bin/env bash

set -euo pipefail

config="${1:?Service configuration required}"
organisation="team-delta-golden-path"
template="$organisation/linkly-service-template"

service=$(jq -er '.service' "$config")
source=$(jq -er '.source.repository' "$config")
commit=$(jq -er '.source.commit' "$config")

destination="$organisation/$service"

workdir=$(mktemp -d)
trap 'rm -rf "$workdir"' EXIT

export GIT_TERMINAL_PROMPT=0

gh auth setup-git

refs=$(git ls-remote "https://github.com/$destination.git")

if [ -n "$refs" ]; then
  echo "Repository $destination is already initialised."
  exit 0
fi

git init "$workdir/source"

git -C "$workdir/source" remote add origin \
  "https://github.com/$source.git"

git -C "$workdir/source" fetch --depth=1 origin "$commit"

git -C "$workdir/source" checkout --detach FETCH_HEAD

actual_commit=$(git -C "$workdir/source" rev-parse HEAD)

if [ "$actual_commit" != "$commit" ]; then
  echo "::error::Source commit does not match the approved commit."
  exit 1
fi

git clone --depth=1 --branch main \
  "https://github.com/$template.git" "$workdir/template"

mkdir "$workdir/repository"

git -C "$workdir/source" archive HEAD |
  tar -x -C "$workdir/repository"

rm -rf "$workdir/repository/.github"

cp -a "$workdir/template/.github" \
  "$workdir/repository/.github"

git -C "$workdir/repository" init -b main

git -C "$workdir/repository" config user.name "linkly-repository-provisioner[bot]"
git -C "$workdir/repository" config user.email "linkly-repository-provisioner[bot]@users.noreply.github.com"

git -C "$workdir/repository" add --all

git -C "$workdir/repository" commit \
  -m "Initialise service from $source@$commit"

git -C "$workdir/repository" remote add origin \
  "https://github.com/$destination.git"

git -C "$workdir/repository" push origin main

echo "Successfully initialised $destination"