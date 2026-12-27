# Bootstrap

The permanent foundations of the platform, such as Terraform state, GitHub's access to AWS and the DNS zone. They live apart from dev and prod, so either environment can be removed and rebuilt without losing them.

## How it works

1. An engineer applies bootstrap by hand, after the change is reviewed.
2. Bootstrap creates the roles the pipelines use to log in to AWS.
3. The pipelines use those roles to build everything else.

It is applied by hand because the pipelines cannot create the role they need to log in.

## What's inside

| Module | What it creates |
| --- | --- |
| `s3` | The buckets that store Terraform state |
| `github-oidc` | The roles GitHub Actions uses, and the limits on them |
| `people-access` | The platform engineers' access to AWS |
| `ecr` | Image repositories, and the settings for new ones |
| `ecr-push-role` | The role that lets service builds publish images |
| `route53` | The DNS zone for every service address |
| `acm` | The public HTTPS certificates |
| `dynamodb` | The table that tracks each service request |
| `platform-dispatcher` | Starts a deployment for commit-tagged images and ignores signature and SBOM pushes |
| `budget-alerts` | The monthly budget and its Slack alerts |
| `database-alerts` | The route from database alarms to Slack |

## How to use it

You need Terraform 1.10 or later, AWS CLI v2 and an account in the `LinklyPlatformEngineers` group. Changes to the pipeline roles need admin access.

```bash
aws login --profile <profile-name>
export AWS_PROFILE=<profile-name>
bash scripts/package-dispatcher.sh
terraform -chdir=terraform/bootstrap init
terraform -chdir=terraform/bootstrap plan
terraform -chdir=terraform/bootstrap apply
```

After changing the dispatcher, check that the plan updates the Lambda code. Until bootstrap is applied, the old dispatcher still sends events for signatures and attestations.

Record each change in the [change log](../../docs/infra-changelog.md).

To let the pipelines use another AWS service, add it to `allowed_services` in the `github-oidc` module.

## Good to know

- **No stored keys.** GitHub proves who it is and gets short-lived AWS credentials.
- **Built-in limits.** A permissions boundary caps the pipeline roles and every role they create.
- **Protected foundations.** Terraform refuses to delete the state buckets, image repositories and DNS zone.
- **Fixed images.** An image tag cannot be overwritten, so a version always means the same image.
- **Keep bootstrap in place.** Leave it out when you remove dev or prod.

## Learn more

- [First-time setup](../../docs/bootstrap-setup.md)
- [Slack alerts](../../docs/slack-alerts.md)
- [ADR-0002: AWS access](https://github.com/team-delta-golden-path/linkly-golden-path/blob/main/docs/adrs/0002-use-sso-permission-sets.md)
- [ADR-0011: image signing](https://github.com/team-delta-golden-path/linkly-golden-path/blob/main/docs/adrs/0011-cosign-keyless-verify-kyverno.md)
