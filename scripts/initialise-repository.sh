#!/usr/bin/env bash

set -euo pipefail

config="${1:?Service configuration required}"
template_commit="${2:?Template commit required}"

organisation="team-delta-golden-path"
template="$organisation/linkly-service-template"

service=$(jq -er '.service' "$config")
source=$(jq -er '.source.repository' "$config")
commit=$(jq -er '.source.commit' "$config")
language=$(jq -r '.source.language // empty' "$config")

destination="$organisation/$service"

[[ "$service" =~ ^[a-z][a-z0-9-]{2,29}$ ]]
[[ "$source" =~ ^team-delta-golden-path/[A-Za-z0-9._-]+$ ]]
[[ "$commit" =~ ^[a-f0-9]{40}$ ]]
[[ "$template_commit" =~ ^[a-f0-9]{40}$ ]]
[[ "$language" =~ ^(go|python)?$ ]]

expected_id=$(terraform -chdir=terraform/repositories output -json repositories |
  jq -er --arg service "$service" '.[$service].id')

actual_id=$(gh api "repos/$destination" --jq '.id')

if [ "$expected_id" != "$actual_id" ]; then
  echo "::error::Destination repository does not match Terraform state." >&2
  exit 1
fi

workdir=$(mktemp -d)
trap 'rm -rf "$workdir"' EXIT

export GIT_TERMINAL_PROMPT=0

gh auth setup-git >&2

fetch_source() {
  local repository="$1"
  local revision="$2"
  local directory="$3"

  git init "$directory" >&2

  git -C "$directory" remote add origin \
    "https://github.com/$repository.git"

  git -C "$directory" fetch --depth=1 origin "$revision"

  git -C "$directory" checkout --detach FETCH_HEAD >&2

  local actual_commit
  actual_commit=$(git -C "$directory" rev-parse HEAD)

  if [ "$actual_commit" != "$revision" ]; then
    echo "::error::Fetched commit does not match the requested revision." >&2
    exit 1
  fi
}

refs=$(git ls-remote "https://github.com/$destination.git")

if [ -n "$refs" ]; then
  git init "$workdir/existing" >&2

  git -C "$workdir/existing" fetch \
    "https://github.com/$destination.git" refs/heads/main

  initial_commit=$(git -C "$workdir/existing" rev-list \
    --max-parents=0 FETCH_HEAD)

  [[ "$initial_commit" =~ ^[a-f0-9]{40}$ ]]

  message=$(git -C "$workdir/existing" show -s \
    --format=%B "$initial_commit")

  if [ "$message" != "Initialise service from $source@$commit" ]; then
    echo "::error::Existing repository initialisation could not be verified." >&2
    exit 1
  fi

  echo "Repository $destination is already initialised." >&2
  echo "$initial_commit"
  exit 0
fi

fetch_source "$source" "$commit" "$workdir/source"
fetch_source "$template" "$template_commit" "$workdir/template"

mkdir "$workdir/repository"

files="HEAD"

if [ -n "$language" ]; then
  files="HEAD:templates/$language"
fi

git -C "$workdir/source" archive "$files" |
  tar -x -C "$workdir/repository"

rm -rf "$workdir/repository/.github"

cp -a "$workdir/template/.github" \
  "$workdir/repository/.github"

# The template's Dependabot file points at templates/, which a service does not have.
cat > "$workdir/repository/.github/dependabot.yml" <<'YAML'
version: 2
updates:
  - package-ecosystem: docker
    directory: /
    schedule:
      interval: weekly
YAML

git -C "$workdir/repository" init -b main >&2

git -C "$workdir/repository" config user.name "linkly-repository-provisioner[bot]"
git -C "$workdir/repository" config user.email "linkly-repository-provisioner[bot]@users.noreply.github.com"

git -C "$workdir/repository" add --all

git -C "$workdir/repository" commit \
  -m "Initialise service from $source@$commit" >&2

initial_commit=$(git -C "$workdir/repository" rev-parse HEAD)

git -C "$workdir/repository" remote add origin \
  "https://github.com/$destination.git"

git -C "$workdir/repository" push origin main >&2

echo "Successfully initialised $destination" >&2
echo "$initial_commit"
