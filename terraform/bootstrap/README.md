# Terraform State Bootstrap

## How It Was Created

Two S3 buckets were provisioned for the dev and prod environments using a reusable Terraform module with `for_each`.

Both buckets are configured with:

- Versioning to support state recovery.
- Encryption at rest through AWS default SSE-S3 encryption.
- All public access blocked.
- Accidental deletion protection through `prevent_destroy`.
- Team, Service, Environment and CostCentre tags.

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

## How to Reuse

The bootstrap infrastructure only needs to be provisioned once. Engineers can reuse the existing remote backends without recreating the S3 buckets.

**Prerequisites:**

- Terraform 1.10 or later.
- AWS CLI configured with an authorised SSO profile.
- Appropriate IAM permissions.

Authenticate with AWS:

```bash
aws sso login --profile <profile-name>
export AWS_PROFILE=<profile-name>
```

From the repository root, initialise the required environment:

**Dev:**

```bash
terraform -chdir=terraform/environments/dev init
```

**Prod:**

```bash
terraform -chdir=terraform/environments/prod init
```

Terraform will automatically connect to the configured S3 backend and use native state locking.

Do not include the bootstrap directory in environment teardown operations.<- Do not add Terraform PR summary as a required check until plan can sign smoke test -->
