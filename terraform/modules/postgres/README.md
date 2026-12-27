# postgres

Makes a private RDS Postgres database for one service in the private subnets. Only the cluster nodes' security group can connect, on port 5432. The password is created and stored by AWS Secrets Manager (`manage_master_user_password`), so it is never in code or state. Deletion protection and the final snapshot are passed in. Both are off in dev and prod, because we destroy the environments often to save cost. Turn them on for a long-lived prod. Outputs the endpoint, the secret ARN, and a policy that can read this secret only.

- **Cost:** unlike SQS and DynamoDB, a database runs (and costs money) 24/7, plus storage and backups. Dev databases are destroyed with the dev environment.
- **Storage:** starts at 20 GB. AWS adds more when free space drops to 10%, up to 100 GB. It never shrinks back.
- **TLS:** Postgres 17 on RDS has `rds.force_ssl = 1` by default, so connections must use TLS.
- **Password:** the secret is named `rds!db-...` by RDS, which External Secrets' `linkly/<env>/platform/*` scope can't read. Services read it directly with `policy_json` through their Pod Identity role.

```hcl
module "payments_db" {
  source = "../../modules/postgres"

  service                     = "payments"
  environment                 = "dev"
  size                        = "small"
  vpc_id                      = module.vpc.vpc_id
  private_subnet_ids          = module.vpc.private_subnet_ids
  allowed_security_group_id   = module.vpc.eks_nodes_security_group_id
  deletion_protection_enabled = false
  final_snapshot_enabled      = false
  alarm_topic_arn             = "arn:aws:sns:eu-west-2:338598051212:linkly-database-alerts"

  tags = {
    Team       = "payments"
    Service    = "payments"
    CostCentre = "payments"
  }
}
```
