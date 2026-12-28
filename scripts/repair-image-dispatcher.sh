#!/usr/bin/env bash
# Run from a linkly-platform checkout with bootstrap access.
set -euo pipefail
export AWS_REGION=eu-west-2 AWS_DEFAULT_REGION=eu-west-2 AWS_PAGER=""
name=linkly-platform-dispatcher
target=module.platform_dispatcher.aws_lambda_function.dispatcher
root=terraform/bootstrap
module=$root/modules/platform-dispatcher
expected=8b1ef1faee214e0ffd8a5cff821613ad6ec1a17e
[[ $(aws sts get-caller-identity --query Account --output text) == 338598051212 ]] || {
  echo 'Wrong AWS account or expired login. Stopping.' >&2
  exit 1
}
git fetch --no-tags origin main
[[ $(git rev-parse "FETCH_HEAD:$module/lambda/handler.py") == "$expected" ]] || {
  echo 'Dispatcher on main has changed. Review the current code first.' >&2
  exit 1
}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
git archive FETCH_HEAD terraform/bootstrap scripts/package-dispatcher.sh scripts/verify-image.sh scripts/dev-configs.sh tests/test_image_dispatch.py | tar -x -C "$work"
cd "$work"
python3 -m unittest discover -s tests -p test_image_dispatch.py
# Read only the handler from the deployed package. Never print the signed URL.
live_hash() {
  aws lambda get-function --function-name "$name" --query Code.Location --output text |
    python3 -c 'import io, sys, urllib.request, zipfile, hashlib
with urllib.request.urlopen(sys.stdin.read().strip(), timeout=30) as r:
    code = zipfile.ZipFile(io.BytesIO(r.read())).read("handler.py")
print(hashlib.sha256(code.replace(b"\r\n", b"\n")).hexdigest())'
}
wanted=$(tr -d '\r' < "$module/lambda/handler.py" | sha256sum | cut -d' ' -f1)
before=$(live_hash)
if [[ "$before" == "$wanted" ]]; then
  echo 'The merged handler is already live. No changes made. Check event routing and repeated deliveries.'
  aws events list-rule-names-by-target --target-arn "arn:aws:lambda:eu-west-2:338598051212:function:$name"
  aws events list-targets-by-rule --rule "$name" --query 'Targets[].{Id:Id,Arn:Arn}'
  exit 0
fi
echo 'Live handler differs from the merged filter. Preparing a Lambda-only plan.'
bash scripts/package-dispatcher.sh
tf() { terraform -chdir="$root" "$@"; }
tf init -input=false
tf plan -input=false -target="$target" -out="$work/dispatcher.plan"
tf show -json "$work/dispatcher.plan" | python3 -c '
import json, sys
target, name = sys.argv[1:]
changes = [r for r in json.load(sys.stdin)["resource_changes"]
           if r["mode"] == "managed" and r["change"]["actions"] != ["no-op"]]
if len(changes) != 1 or changes[0]["address"] != target:
    sys.exit("Expected exactly one dispatcher change.")
change = changes[0]["change"]
if change["actions"] != ["update"]:
    sys.exit("Expected an in-place update.")
before, after = change["before"], change["after"]
if before["function_name"] != name or after["function_name"] != name:
    sys.exit("Unexpected Lambda name.")
if not after.get("source_code_hash") or before["source_code_hash"] == after["source_code_hash"]:
    sys.exit("No dispatcher code update found.")
' "$target" "$name" || { echo 'Plan validation failed. Nothing applied.' >&2; exit 1; }
echo 'Review the plan above. Type apply to update the dispatcher only.'
read -r answer </dev/tty
[[ "$answer" == apply ]] || exit 1
tf apply -input=false "$work/dispatcher.plan"
aws lambda wait function-updated-v2 --function-name "$name"
[[ $(live_hash) == "$wanted" ]] || { echo 'Live code verification failed.' >&2; exit 1; }
echo 'Verified the merged handler in AWS. Record the bootstrap apply in docs/infra-changelog.md.'
echo 'Already queued runs remain. Check the next build for one image-ready dispatch.'
