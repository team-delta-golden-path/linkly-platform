# dynamodb

Makes an on-demand DynamoDB table for one service, with string keys `pk` (partition) and `sk` (sort). `size` caps reads and writes per second at 100, 1000 or 4000. Encryption is on, and point-in-time recovery is passed in. It is off in dev and prod, because we destroy the environments often to save cost. Turn it on for a long-lived prod. Outputs a policy that gives access to this table only.

```hcl
module "payments_table" {
  source = "../../modules/dynamodb"

  service                        = "payments"
  environment                    = "dev"
  size                           = "small"
  point_in_time_recovery_enabled = false

  tags = {
    Team       = "payments"
    Service    = "payments"
    CostCentre = "payments"
  }
}
```
