#!/usr/bin/env bash

set -euo pipefail

config="${1:?Service configuration required}"
template_commit="${2:?Template commit required}"

organisation="team-delta-golden-path"
template="$organisation/linkly-service-template"

service=$(jq -er '.service' "$config")
source=$(jq -er '.source.repository' "$config")
commit=$(jq -er '.source.commit' "$config")

destination="$organisation/$service"

[[ "$service" =~ ^[a-z][a-z0-9-]{2,29}$ ]]
[[ "$source" =~ ^team-delta-golden-path/[A-Za-z0-9._-]+$ ]]
[[ "$commit" =~ ^[a-f0-9]{40}$ ]]
[[ "$template_commit" =~ ^[a-f0-9]{40}$ ]]

expected_id=$(terraform -chdir=terraform/repositories output -json repositories |
  jq -er --arg service "$service" '.[$service].id')

actual_id=$(gh api "repos/$destination" --jq '.id')

if [ "$expected_id" != "$actual_id" ]; then
  echo "::error::Destination repository does not match Terraform state."
  exit 1
fi

workdir=$(mktemp -d)
trap 'rm -rf "$workdir"' EXIT

export GIT_TERMINAL_PROMPT=0

gh auth setup-git

fetch_source() {
  local repository="$1"
  local revision="$2"
  local directory="$3"

  git init "$directory"

  git -C "$directory" remote add origin \
    "https://github.com/$repository.git"

  git -C "$directory" fetch --depth=1 origin "$revision"

  git -C "$directory" checkout --detach FETCH_HEAD

  local actual_commit
  actual_commit=$(git -C "$directory" rev-parse HEAD)

  if [ "$actual_commit" != "$revision" ]; then
    echo "::error::Fetched commit does not match the requested revision."
    exit 1
  fi
}

refs=$(git ls-remote "https://github.com/$destination.git")

if [ -n "$refs" ]; then
  initial_commit=$(gh api --paginate "repos/$destination/commits?sha=main&per_page=100" \
    --jq '.[].commit.message' | tail -n 1)

  if [ "$initial_commit" != "Initialise service from $source@$commit" ]; then
    echo "::error::Existing repository initialisation could not be verified."
    exit 1
  fi

  echo "Repository $destination is already initialised."
  exit 0
fi

fetch_source "$source" "$commit" "$workdir/source"
fetch_source "$template" "$template_commit" "$workdir/template"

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