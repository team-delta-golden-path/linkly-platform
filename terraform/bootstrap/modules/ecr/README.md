# ECR Repositories

Creates one ECR repository per service, named after the service's GitHub repo so the shared build workflow can push to it. Tags are immutable, images are scanned on push, and repositories are protected from destroy because they hold the signed images and live in bootstrap, which is never torn down.

```bash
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