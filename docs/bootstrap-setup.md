# First-time bootstrap setup

This only needs to be done once. Engineers then use the existing state.

Two S3 buckets were provisioned for the dev and prod environments using a reusable Terraform module with `for_each`.

Both buckets are configured with:

- Versioning to support state recovery.
- Encryption at rest through AWS default SSE-S3 encryption.
- All public access blocked.
- Accidental deletion protection through `prevent_destroy`.
- Team, Component and Environment tags.

The buckets were initially provisioned using local Terraform state. From `terraform/bootstrap/`:

```bash
terraform init
terraform plan
terraform apply
```

Once provisioned, `backend.tf` was configured and the bootstrap state migrated to S3:

```bash
terraform init -migrate-state
```

Native S3 state locking was enabled using `use_lockfile = true`, preventing concurrent state modifications without requiring DynamoDB.

The bootstrap state is stored separately from the dev and prod state files, ensuring the state buckets remain deployed when environment infrastructure is torn down.
