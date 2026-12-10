# ECR Repositories

Creates one ECR repository per service, named after the service's GitHub repo so the shared build workflow can push to it. Tags are immutable, images are scanned on push as a second check after Grype in the build workflow, and repositories are protected from destroy because they hold the signed images and live in bootstrap, which is never torn down.

Each repository keeps the newest `tagged_images_to_keep` tagged images and older ones expire. Untagged entries (cosign signatures, SBOM attestations and image index manifests) are never expired, because removing them would break images and signature verification.

```hcl
module "ecr" {
  source                = "./modules/ecr"
  repository_names      = ["linkly-service-template"]
  tagged_images_to_keep = 50

  tags = {
    Team       = "platform"
    Service    = "platform"
    CostCentre = "platform"
    Component  = "registry"
  }
}
```