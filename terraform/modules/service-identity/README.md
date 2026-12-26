# service-identity

Gives one service its own AWS permissions, with no stored keys.

Creates:
- An IAM role called `svc-<service>-<environment>`
- One policy for each resource the service asked for, for example its queue or bucket
- An EKS Pod Identity association, so only that service's pods can use the role

Every role has the permissions boundary, so a service can never go over the platform's limits.

## Usage

```hcl
module "service_identity" {
  source = "../../modules/service-identity"

  service                  = "link-preview"
  environment              = "dev"
  cluster_name             = module.eks.cluster_name
  permissions_boundary_arn = var.permissions_boundary_arn

  resource_policies = {
    queue = [
      {
        Effect   = "Allow"
        Action   = ["sqs:SendMessage"]
        Resource = [module.queue["link-preview"].queue_arn]
      }
    ]
  }

  tags = {
    Team       = "links"
    Service    = "link-preview"
    CostCentre = "links"
  }
}
```
