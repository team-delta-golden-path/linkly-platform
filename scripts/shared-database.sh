#!/usr/bin/env bash
# Usage: shared-database.sh SERVICE ENVIRONMENT
# Prints the service's DB_HOST and DB_SECRET_ARN as JSON.
# If the service is on the shared server, it first makes the service's database and login there. Safe to run again.
set -euo pipefail

service="${1:?Service required}"
environment="${2:?Environment required}"

[[ "$service" =~ ^[a-z][a-z0-9-]{2,29}$ ]]
[[ "$environment" == "dev" || "$environment" == "prod" ]]

work=$(mktemp -d)
job="setup-$service"
export KUBECONFIG="$work/kubeconfig"

cleanup() {
  if [ -f "$KUBECONFIG" ]; then
    kubectl -n databases delete job "$job" --ignore-not-found >&2 || true
    kubectl -n databases delete secret "$job" --ignore-not-found >&2 || true
  fi
  rm -rf "$work"
}
trap cleanup EXIT

settings() {
  aws rds describe-db-instances \
    --db-instance-identifier "$1" \
    --query 'DBInstances[0].{DB_HOST: Endpoint.Address, DB_SECRET_ARN: MasterUserSecret.SecretArn}' \
    --output json
}

secret="linkly/$environment/services/$service/postgres"

# No secret here means the service has its own server.
if ! secret_arn=$(aws secretsmanager describe-secret --secret-id "$secret" --query ARN --output text 2> "$work/error"); then
  if grep -q ResourceNotFoundException "$work/error"; then
    settings "$service-$environment"
    exit 0
  fi
  cat "$work/error" >&2
  exit 1
fi

server=$(settings "shared-$environment")
host=$(jq -er '.DB_HOST' <<< "$server")
admin_arn=$(jq -er '.DB_SECRET_ARN' <<< "$server")
database="${service//-/_}"

# The size on the form decides how many connections the service can open.
size=$(jq -r '.resources.postgres.size // "small"' "terraform/services/$environment/$service.json")

case "$size" in
  medium) connections=40 ;;
  large) connections=60 ;;
  *) connections=20 ;;
esac

if ! aws secretsmanager get-secret-value --secret-id "$secret" --query SecretString --output text > "$work/login" 2> "$work/error"; then
  if ! grep -q ResourceNotFoundException "$work/error"; then
    cat "$work/error" >&2
    exit 1
  fi

  jq -nc --arg username "svc_$database" --arg password "$(openssl rand -hex 24)" \
    '{username: $username, password: $password}' > "$work/login"
  aws secretsmanager put-secret-value --secret-id "$secret" --secret-string "file://$work/login" > /dev/null
fi

aws secretsmanager get-secret-value --secret-id "$admin_arn" --query SecretString --output text > "$work/admin"

mkdir "$work/env"
printf '%s' "$host" > "$work/env/PGHOST"
printf '%s' "shared" > "$work/env/PGDATABASE"
printf '%s' "require" > "$work/env/PGSSLMODE"
printf '%s' "$database" > "$work/env/DB_NAME"
printf '%s' "$connections" > "$work/env/DB_CONNECTIONS"
jq -j '.username' "$work/admin" > "$work/env/PGUSER"
jq -j '.password' "$work/admin" > "$work/env/PGPASSWORD"
jq -j '.username' "$work/login" > "$work/env/DB_ROLE"
jq -j '.password' "$work/login" > "$work/env/DB_PASSWORD"

cat > "$work/env/SETUP_SQL" <<'SQL'
\getenv role DB_ROLE
\getenv password DB_PASSWORD
\getenv database DB_NAME
\getenv connections DB_CONNECTIONS
SELECT format('CREATE ROLE %I', :'role') WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = :'role') \gexec
ALTER ROLE :"role" LOGIN PASSWORD :'password' CONNECTION LIMIT :connections;
GRANT :"role" TO CURRENT_USER;
SELECT format('CREATE DATABASE %I OWNER %I', :'database', :'role') WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = :'database') \gexec
REVOKE ALL ON DATABASE :"database" FROM PUBLIC;
REVOKE ALL ON DATABASE shared FROM PUBLIC;
SQL

aws eks update-kubeconfig --name "linkly-eks-$environment" --region eu-west-2 > /dev/null

kubectl create namespace databases --dry-run=client -o yaml | kubectl apply -f - >&2
kubectl -n databases delete job "$job" --ignore-not-found >&2
kubectl -n databases create secret generic "$job" --from-file="$work/env" --dry-run=client -o yaml | kubectl apply -f - > /dev/null

# Only the cluster can reach the database, so the setup runs there.
kubectl apply -f - >&2 <<YAML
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
          command: ["sh", "-c", "printf '%s\n' \"\$SETUP_SQL\" | psql -v ON_ERROR_STOP=1"]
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

if ! kubectl -n databases wait --for=condition=complete "job/$job" --timeout=180s >&2; then
  kubectl -n databases get pods -l "job-name=$job" >&2 || true
  kubectl -n databases logs "job/$job" >&2 || true
  echo "::error::Could not set up the database for $service" >&2
  exit 1
fi

jq -n --arg host "$host" --arg arn "$secret_arn" '{DB_HOST: $host, DB_SECRET_ARN: $arn}'
