#!/usr/bin/env bash
set -euo pipefail

REGION="eu-west-2"
SUMMARY="${GITHUB_STEP_SUMMARY:-/dev/stdout}"
found=0
TARGET="${1:-all}" # dev, prod or all

case "$TARGET" in
  dev | prod | all) ;;
  *)
    echo "Usage: check-running.sh [dev|prod|all]" >&2
    exit 2
    ;;
esac

hours_since() {
  local created
  created=$(date -d "$1" +%s 2>/dev/null || gdate -d "$1" +%s)
  echo $(( ($(date +%s) - created) / 3600 ))
}

check_nat_gateways() {
  aws ec2 describe-nat-gateways --region "$REGION" \
    --query "NatGateways[?State=='available' || State=='pending'].[NatGatewayId, Tags[?Key=='Environment'] | [0].Value, CreateTime]" \
    --output text
}

check_elastic_ips() {
  aws ec2 describe-addresses --region "$REGION" \
    --query "Addresses[].[PublicIp, Tags[?Key=='Environment'] | [0].Value, 'None']" \
    --output text
}

check_load_balancers() {
  local arn env name created
  for arn in $(aws elbv2 describe-load-balancers --region "$REGION" --query 'LoadBalancers[].LoadBalancerArn' --output text); do
    env=$(aws elbv2 describe-tags --region "$REGION" --resource-arns "$arn" \
      --query "TagDescriptions[0].Tags[?Key=='Environment'] | [0].Value" \
      --output text)
    read -r name created <<< "$(aws elbv2 describe-load-balancers --region "$REGION" --load-balancer-arns "$arn" \
      --query "LoadBalancers[0].[LoadBalancerName, CreatedTime]" \
      --output text)"
    printf '%s\t%s\t%s\n' "$name" "$env" "$created"
  done
}

check_eks_clusters() {
  for name in $(aws eks list-clusters --region "$REGION" --query 'clusters[]' --output text); do
    aws eks describe-cluster --region "$REGION" --name "$name" \
      --query "cluster.[name, tags.Environment, createdAt]" \
      --output text
  done
}

check_ec2_instances() {
  aws ec2 describe-instances --region "$REGION" \
    --query "Reservations[].Instances[] | [?State.Name!='terminated' && State.Name!='shutting-down'].[InstanceId, (Tags[?Key=='Environment'] | [0].Value) || (Tags[?Key=='eks:eks-cluster-name'] | [0].Value), LaunchTime]" \
    --output text
}

check_ebs_volumes() {
  aws ec2 describe-volumes --region "$REGION" \
    --query "Volumes[?State=='available'].[VolumeId, (Tags[?Key=='Environment'] | [0].Value) || (Tags[?Key=='eks:eks-cluster-name'] | [0].Value), CreateTime]" \
    --output text
}

# Stopped databases are listed too, because their storage still bills
check_rds_databases() {
  aws rds describe-db-instances --region "$REGION" \
    --query "DBInstances[].[DBInstanceIdentifier, TagList[?Key=='Environment'] | [0].Value, InstanceCreateTime]" \
    --output text
}

CHECKS=(
  "NAT gateway;check_nat_gateways"
  "Elastic IP;check_elastic_ips"
  "Load balancer;check_load_balancers"
  "EKS cluster;check_eks_clusters"
  "EC2 instance;check_ec2_instances"
  "Unattached EBS volume;check_ebs_volumes"
  "RDS database;check_rds_databases"
)

echo "## Still running in $REGION ($TARGET)" >> "$SUMMARY"

for check in "${CHECKS[@]}"; do
  IFS=';' read -r label func <<< "$check"
  results=$("$func")

  while read -r id env created; do
    if [ -z "$id" ]; then
      continue
    fi
    if [ -z "$env" ] || [ "$env" = "None" ]; then
      env="unknown"
    fi
    env="${env#linkly-eks-}" # the cluster linkly-eks-dev means dev
    # Skip the other environment. Anything unknown still counts.
    if [ "$TARGET" != "all" ] && [ "$env" != "$TARGET" ] && [ "$env" != "unknown" ]; then
      continue
    fi
    if [ "$created" = "None" ]; then
      echo "- $label \`$id\` $env" >> "$SUMMARY"
    else
      echo "- $label \`$id\` $env, up $(hours_since "$created")h" >> "$SUMMARY"
    fi
    found=$((found + 1))
  done <<< "$results"
done

if [ "$found" -gt 0 ]; then
  echo "Found $found resource(s) still running" >> "$SUMMARY"
  exit 1
fi

echo "Nothing running" >> "$SUMMARY"
