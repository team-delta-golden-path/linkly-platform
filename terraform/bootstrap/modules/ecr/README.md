# ECR Repositories

Creates the ECR repositories listed in `repository_names`, each named after its GitHub repo so the shared build workflow can push to it, and a creation template so a new service's repository is created on its first push. Tags are immutable. Listed repositories are scanned on push as a second check after Trivy in the build workflow, and are protected from destroy because they hold the signed images and live in bootstrap, which is never torn down.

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