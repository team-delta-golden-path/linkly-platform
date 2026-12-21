# postgres

Makes a private RDS Postgres database for one service in the private subnets. Only the cluster nodes' security group can connect, on port 5432. The password is created and stored by AWS Secrets Manager (`manage_master_user_password`), so it is never in code or state. Deletion protection and the final snapshot are passed in (on in prod, off in dev). Outputs the endpoint, the secret ARN for External Secrets, and a policy that can read this secret only.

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

  tags = {
    Team       = "payments"
    Service    = "payments"
    CostCentre = "payments"
  }
}
```
