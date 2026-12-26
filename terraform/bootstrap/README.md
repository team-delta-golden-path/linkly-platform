# Terraform Bootstrap

Bootstrap holds what must survive a teardown. It has its own state and is applied by hand, never by the pipeline.

| Module | What it creates |
| --- | --- |
| `s3` | The dev and prod state buckets |
| `github_oidc` | The GitHub OIDC provider, pipeline roles and permissions boundary |
| `ecr_push_role` | The role that service builds use to push images |
| `ecr` | ECR repositories and the template for new ones |
| `route53` | The DNS zone |
| `people_access` | The `LinklyPlatformEngineers` IAM group and its policies |
| `budget_alerts` | The monthly budget and its Slack alerts |
| `orchestration` | The DynamoDB table that tracks service requests |
| `platform_dispatcher` | The Lambda function that starts deployments |
| `acm` | The public TLS certificate |
| `database_alerts` | The Slack alerts for database alarms |

## How the State Buckets Were Created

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

## How to Reuse

The bootstrap infrastructure only needs to be provisioned once. Engineers can reuse the existing remote backends without recreating the S3 buckets.

**Prerequisites:**

- Terraform 1.10 or later.
- A recent AWS CLI v2 (for `aws login`).
- An IAM user in the `LinklyPlatformEngineers` group. Some bootstrap changes, such as to the pipeline roles, need admin permissions beyond this group.

Authenticate with AWS:

```bash
aws login --profile <profile-name>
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

Do not include the bootstrap directory in environment teardown operations.