# ECR Repositories

Creates one ECR repository per service, named after the service's GitHub repo so the shared build workflow can push to it. Tags are immutable, and repositories are protected from destroy because they hold the signed images and live in bootstrap, which is never torn down. Images are scanned by Grype in the shared build workflow before they are pushed, so ECR scan on push is not enabled.

```hcl
module "ecr" {
  source           = "./modules/ecr"
  repository_names = ["linkly-service-template"]

  tags = {
    Team       = "platform"
    Service    = "platform"
    CostCentre = "platform"
    Component  = "registry"
  }
}
```