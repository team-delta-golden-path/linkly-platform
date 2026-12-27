#!/usr/bin/env bash
# Run from the repository root. Use real Git trees and stub only the GitHub API.
set -euo pipefail
script="$PWD/scripts/apply.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
git init -q -b main "$tmp/source"
cd "$tmp/source"
git config user.name Test
git config user.email test@example.invalid
git commit -qm base --allow-empty
export GITHUB_SHA=$(git rev-parse HEAD)
export GITHUB_REF=refs/heads/main GITHUB_REPOSITORY=test/platform
export GITHUB_OUTPUT="$tmp/output" GITHUB_STEP_SUMMARY="$tmp/summary"
git clone -q --depth=1 "file://$tmp/source" "$tmp/runner"

gh() {
  case "$2" in
    */commits/main) echo "$tip" ;;
    */actions/workflows/*) printf '%s\t%s\t%s\turl\n' "${status:-completed}" "${result:-success}" "$tip" ;;
    *) return 1 ;;
  esac
}
export -f gh

check() {
  local path=$1 dev=$2 repos=$3 prod=$4
  git reset -q --hard "$GITHUB_SHA"
  mkdir -p "$(dirname "$path")"
  echo change > "$path"
  git add "$path"
  git commit -qm change
  export tip=$(git rev-parse HEAD)
  (
    cd "$tmp/runner"
    for env in dev repositories prod; do
      case "$env" in
        dev) expected=$dev ;;
        repositories) expected=$repos ;;
        prod) expected=$prod ;;
      esac
      : > "$GITHUB_OUTPUT"
      bash "$script" latest "$env"
      grep -qx "latest=$expected" "$GITHUB_OUTPUT" || { echo "Failed $env for $path"; exit 1; }
    done
    if bash "$script" dev-first prod; then passed=true; else passed=false; fi
    [[ $passed == "$dev" ]] || { echo "Dev guard failed for $path"; exit 1; }
  )
}

# Can the queued dev, repositories and prod runs still proceed?
check README.md true true true
check terraform/modules/bucket/README.md true true true
check terraform/repositories/README.md true true true
check terraform/services/prod/demo.json true true false
check terraform/environments/prod/main.tf true true false
check terraform/services/dev/demo.json false false true
check terraform/environments/dev/main.tf false true true
check terraform/modules/vpc/main.tf false true false
check terraform/catalogue/resources.json false true false
check terraform/modules/github-repo/main.tf true false true
check terraform/bootstrap/modules/ecr-push-role/main.tf true false true
check terraform/repositories/main.tf true false true

cd "$tmp/runner"
tip=$GITHUB_SHA
bash "$script" dev-first prod
if result=failure bash "$script" dev-first prod; then exit 1; fi
if status=in_progress bash "$script" dev-first prod; then exit 1; fi
if tip=invalid bash "$script" dev-first prod; then exit 1; fi
if GITHUB_REF=refs/heads/other bash "$script" latest dev; then exit 1; fi
echo 'Apply input checks passed'
