#!/usr/bin/env bash
# Checks the parts of docs/terraform-standards.md that TFLint cannot.
# Runs locally too: bash scripts/standards.sh
set -uo pipefail

fail=0
files=$(find terraform -name '*.tf' -not -path '*/.terraform/*')

report() {
  # $1 = grep pattern, $2 = message, $3 = file name the block is allowed in (optional)
  local pattern="$1" message="$2" allowed="${3:-}"
  local hits
  for f in $files; do
    [ -n "$allowed" ] && [ "$(basename "$f")" = "$allowed" ] && continue
    hits=$(grep -nE "$pattern" "$f" || true)
    [ -z "$hits" ] && continue
    while IFS= read -r line; do
      echo "::error file=$f,line=${line%%:*}::$message"
      fail=1
    done <<< "$hits"
  done
}

report '^\s*count\s*='                    'Use for_each, not count (docs/terraform-standards.md).'
report '^data\s+"'                         'Put data sources in data.tf.' data.tf
report '^locals\s*\{'                      'Put locals in locals.tf.' locals.tf
report 'ignore_changes\s*=\s*all'          'Do not use ignore_changes = all. List the attributes and say why.'

# prevent_destroy blocks teardown (ADR-0001), so it is only allowed in terraform/bootstrap.
for f in $files; do
  case "$f" in terraform/bootstrap/*) continue ;; esac
  while IFS= read -r line; do
    [ -z "$line" ] && continue
    echo "::error file=$f,line=${line%%:*}::prevent_destroy is only allowed in terraform/bootstrap (ADR-0001 teardown)."
    fail=1
  done <<< "$(grep -nE '^\s*prevent_destroy\s*=\s*true' "$f" || true)"
done

[ "$fail" -eq 0 ] && echo "Terraform standards: all checks passed."
exit "$fail"
