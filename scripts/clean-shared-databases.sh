#!/usr/bin/env bash
# Usage: clean-shared-databases.sh ENVIRONMENT
# Deletes databases and logins on the shared server when their service file is gone from terraform/services.
set -euo pipefail
shopt -s nullglob

environment="${1:?Environment required}"
[[ "$environment" == "dev" || "$environment" == "prod" ]]

# An empty list would delete every database, so stop if no service files are found.
keep=""
for config in terraform/services/"$environment"/*.json; do
  service=$(jq -er '.service' "$config")
  keep="$keep,${service//-/_}"
done
keep="${keep#,}"

if [ -z "$keep" ]; then
  echo "::error::No service files found for $environment, so nothing was cleaned up"
  exit 1
fi

work=$(mktemp -d)
job="clean-shared-databases"
export KUBECONFIG="$work/kubeconfig"

cleanup() {
  if [ -f "$KUBECONFIG" ]; then
    kubectl -n databases delete job "$job" --ignore-not-found || true
    kubectl -n databases delete secret "$job" --ignore-not-found || true
  fi
  rm -rf "$work"
}
trap cleanup EXIT

server=$(aws rds describe-db-instances \
  --db-instance-identifier "shared-$environment" \
  --query 'DBInstances[0].{host: Endpoint.Address, secret: MasterUserSecret.SecretArn}' \
  --output json)

secret=$(jq -er '.secret' <<< "$server")
aws secretsmanager get-secret-value --secret-id "$secret" --query SecretString --output text > "$work/admin"

mkdir "$work/env"
jq -j '.host' <<< "$server" > "$work/env/PGHOST"
printf '%s' "shared" > "$work/env/PGDATABASE"
printf '%s' "require" > "$work/env/PGSSLMODE"
printf '%s' "$keep" > "$work/env/KEEP"
jq -j '.username' "$work/admin" > "$work/env/PGUSER"
jq -j '.password' "$work/admin" > "$work/env/PGPASSWORD"

# Only databases made by shared-database.sh are looked at: the owner is always svc_ plus the database name.
cat > "$work/env/CLEAN_SQL" <<'SQL'
\getenv keep KEEP
SELECT format('DROP DATABASE %I WITH (FORCE)', d.datname)
FROM pg_database d
JOIN pg_roles r ON r.oid = d.datdba
WHERE r.rolname = 'svc_' || d.datname
  AND d.datname <> ALL (string_to_array(:'keep', ',')) \gexec
SELECT format('DROP ROLE %I', r.rolname)
FROM pg_roles r
WHERE starts_with(r.rolname, 'svc_')
  AND substr(r.rolname, 5) <> ALL (string_to_array(:'keep', ',')) \gexec
SQL

aws eks update-kubeconfig --name "linkly-eks-$environment" --region eu-west-2 > /dev/null

kubectl create namespace databases --dry-run=client -o yaml | kubectl apply -f -
kubectl -n databases delete job "$job" --ignore-not-found
kubectl -n databases create secret generic "$job" --from-file="$work/env" --dry-run=client -o yaml | kubectl apply -f - > /dev/null

kubectl apply -f - <<YAML
apiVersion: batch/v1
kind: Job
metadata:
  name: $job
  namespace: databases
spec:
  backoffLimit: 2
  activeDeadlineSeconds: 170
  template:
    spec:
      restartPolicy: Never
      automountServiceAccountToken: false
      securityContext:
        runAsNonRoot: true
        runAsUser: 70
      containers:
        - name: psql
          image: public.ecr.aws/docker/library/postgres:17-alpine
          command: ["sh", "-c", "printf '%s\n' \"\$CLEAN_SQL\" | psql -e -v ON_ERROR_STOP=1"]
          envFrom:
            - secretRef:
                name: $job
          securityContext:
            allowPrivilegeEscalation: false
            capabilities:
              drop: ["ALL"]
          resources:
            requests:
              cpu: 50m
              memory: 64Mi
YAML

result=0
kubectl -n databases wait --for=condition=complete "job/$job" --timeout=180s || result=1
kubectl -n databases logs "job/$job" || true

if [ "$result" -ne 0 ]; then
  echo "::error::Could not clean up the shared server in $environment"
  exit 1
fi
