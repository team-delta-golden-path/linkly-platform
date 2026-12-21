# bucket

Makes a private S3 bucket for one service: public access blocked, bucket owner enforced, encrypted, and versioning on when `type = "versioned"`. Outputs a policy that gives access to this bucket only.

```hcl
module "payments_bucket" {
  source = "../../modules/bucket"

  service       = "payments"
  environment   = "dev"
  type          = "standard"
  force_destroy = true

  tags = {
    Team       = "payments"
    Service    = "payments"
    CostCentre = "payments"
  }
}
```
