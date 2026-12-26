# github-oidc

Lets GitHub Actions log into AWS without stored keys.

Creates:
- The GitHub OIDC provider in AWS
- A pipeline role that GitHub Actions can assume to apply changes
- A read-only plan role for PR plans
- A read-only role for the "Check nothing is running" workflow (`linkly-check-running`)
- A permissions boundary on all three roles. The pipeline cannot change these roles, and any role it creates must carry the same boundary

## Usage

module "github_oidc" {
  source        = "./modules/github-oidc"
  github_org    = "team-delta-golden-path"
  github_org_id = "362832112"

  state_bucket_arns = module.s3.state_bucket_arns

  github_repos = {
    "linkly-platform" = "1483654082"
  }
}

## Inputs

| Name | Required | Default | What it is |
|---|---|---|---|
| `github_org_id` | Yes | | GitHub org ID (number) |
| `state_bucket_arns` | Yes | | ARNs of the Terraform state buckets |
| `github_repos` | Yes | | Map of repo name to repo ID |
| `role_name` | No | `github-actions-pipeline` | Name of the pipeline role |
| `boundary_name` | No | `pipeline-permissions-boundary` | Name of the boundary policy |
| `allowed_services` | No | See `variables.tf` | AWS services the pipeline can use |
| `tags` | No | `{}` | Tags for every resource |

## Outputs

| Name | What it is |
|---|---|
| `role_arn` | Role ARN to use in workflows |
| `boundary_arn` | Boundary policy ARN |
| `oidc_provider_arn` | OIDC provider ARN |

## Using it in a workflow

permissions:
  id-token: write
  contents: read

steps:
  - uses: aws-actions/configure-aws-credentials@dc15517bef6b1d2dbba9c6871a971c61ecfbc08e # v6.3.2
    with:
      role-to-assume: <role_arn>
      aws-region: eu-west-2

Get the role ARN with `terraform output github_actions_role_arn` in the bootstrap folder.

## Adding rules

- More AWS services: add them to `allowed_services`
- More restrictions: add a new `Deny` statement to the boundary policy in `main.tf`

## Notes

- Only one GitHub OIDC provider can exist per AWS account
- This is part of bootstrap, so it is applied by hand by an engineer with admin permissions after the PR is merged. The pipeline cannot create its own role
- Our org uses GitHub's immutable OIDC subject (`repo:org@orgId/repo@repoId:...`), so repo IDs are needed. Get one with `gh api repos/<org>/<repo> --jq .id`