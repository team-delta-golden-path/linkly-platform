# Terraform standards

Every module and environment in this repo follows these rules. Reviewers check PRs against this list.

## Files in a module

Each module in `terraform/modules/<name>/` uses the same files. `main.tf`, `variables.tf` and `outputs.tf` always exist (TFLint checks this), even if `outputs.tf` is empty. Leave the other files out if they would be empty.

| File | Holds |
| --- | --- |
| `versions.tf` | `terraform` block with `required_providers` |
| `main.tf` | Resources. Split into named files (for example `security-groups.tf`) once it passes about 150 lines |
| `variables.tf` | Inputs. Every variable has `type` and `description` |
| `outputs.tf` | Outputs. Every output has `description` |
| `locals.tf` | All `locals` blocks |
| `data.tf` | All `data` sources |
| `README.md` | One paragraph on what the module makes, and an example call. Write one for every new module; some older modules do not have one yet |

## Repeating resources: `for_each`, not `count`

- Use `for_each` over a map or set with stable keys (for example AZ name). With `count`, removing one item renumbers the rest and Terraform destroys and recreates them.
- Refer to one `for_each` instance by its key, for example `aws_subnet.public["eu-west-2a"]`. `[0]` is fine on a list output, such as `module.vpc.private_subnet_ids[0]`.
- No on/off switch variables (`create_x = true/false`). If an environment does not need a resource, it does not call that module.
- `for_each` is the first argument in the block, followed by a blank line.

## Modules take values, they do not decide them

- No `var.environment == "prod" ? ... : ...` inside a module. Pass the value in (for example `az_count`, `retention_in_days`) and set it in `terraform/environments/<env>/terraform.tfvars`.
- No hard-coded account IDs, region names or ARNs. Use `data "aws_caller_identity"` and `data "aws_region"`, named `current`.
- Names include the environment, for example `"${var.name_prefix}-nat"`.

## Variables

- Every variable has `type` and `description`. Plural names for lists and maps (`subnet_ids`). Positive names (`encryption_enabled`, not `encryption_disabled`).
- Add a `validation` block wherever a typo could cost money or break prod (environment names, instance sizes, CIDRs, retention days).
- Outputs follow `{name}_{type}_{attribute}`, for example `private_subnet_ids`, `vpc_id`.

## Lifecycle rules

We tear dev and prod down between sessions (ADR-0001), so `prevent_destroy` goes only on things that must survive a teardown.

| Rule | Use on | Never on |
| --- | --- | --- |
| `prevent_destroy = true` | State buckets, ECR repositories, Route 53 hosted zone, KMS keys, the GitHub OIDC provider and roles (everything in `bootstrap`) | VPC, EKS, NAT, load balancers, log groups: these are destroyed every teardown |
| `create_before_destroy = true` | Resources that must not have a gap when replaced: security groups (use `name_prefix`), launch templates, ACM certificates | Anything with a fixed unique name, because the new one cannot be created while the old one exists |
| `ignore_changes = [...]` | Only attributes another system changes on purpose, with a comment saying which system (for example EKS Auto Mode managing tags on subnets) | Never `ignore_changes = all` |
| `replace_triggered_by` | Rarely, with a comment | |

Order inside a block: arguments, then `tags`, then `depends_on`, then `lifecycle`, each separated by one blank line.

S3 buckets we keep (state, logs) have versioning on and a lifecycle configuration that expires old non-current versions after 30 days, so they don't grow forever on the card.

## Tags (ADR-0013)

- `Environment`, `Project` and `ManagedBy` come from provider `default_tags` in each environment.
- `Team`, `Service` and `CostCentre` come from a `map(string)` input on each module with taggable resources, merged into every one: `tags = merge(var.tags, { Name = "..." })`. Most modules call it `tags`; vpc, iam, eks, nlb and cloudwatch use `vpc_tags`, `iam_tags`, `eks_tags`, `nlb_tags` and `cloudwatch_tags`.

## Naming

- `snake_case` for resources, variables, outputs and locals.
- Resource names say what the thing is (`aws_subnet.private`), not its type again (`aws_subnet.private_subnet`). Use `this` when a module makes only one of a type.
- Data sources for the current account and region are always `current`.

## Resources to prefer

- Security group rules: `aws_vpc_security_group_ingress_rule` and `aws_vpc_security_group_egress_rule`, one rule per resource, not `aws_security_group_rule` or inline `ingress` blocks.
- IAM policies: `data "aws_iam_policy_document"` or `jsonencode`.

## PRs

- One module or change per PR. Do not include workflow or unrelated changes.
- A new module is called from `terraform/environments/dev` and `prod` in the same PR, so CI validates it and the plan shows what it makes. A module nobody calls is never checked.
- No commented-out code. Unfinished work goes in a ticket.
- `terraform fmt -recursive` before pushing. Checks must pass before review.
- Record applied changes in `docs/infra-changelog.md`.

## State and environments (already in place, keep it this way)

- Remote state in S3, encrypted, versioned, `prevent_destroy`, locked with `use_lockfile = true` (Terraform 1.10+ native S3 locking, no DynamoDB table needed).
- One folder and one state per environment (`environments/dev`, `environments/prod`), no workspaces.
- Changes go through a PR plan and an apply from `main` with the apply role. Nobody runs `apply` from a laptop.

## How CI enforces this

All of these run as jobs in the Terraform PR workflow and must pass before the plan runs. Run them locally before pushing: `terraform fmt -recursive terraform`, `bash scripts/validate.sh`, `tflint --init && tflint --recursive --config="$PWD/.tflint.hcl" --minimum-failure-severity=notice`.

| Rule | Check |
| --- | --- |
| Formatting | `terraform fmt -check` |
| Every module and environment is valid | `scripts/validate.sh` runs `terraform validate` on `environments/*`, `bootstrap` and every `modules/*` folder |
| Standard module files, typed and documented variables and outputs, snake_case names, no unused declarations, version constraints | TFLint with the `all` preset (`.tflint.hcl`), failing on notices and warnings |
| No `count`, `data` only in `data.tf`, `locals` only in `locals.tf`, no `ignore_changes = all`, `prevent_destroy` only in `bootstrap` | `scripts/standards.sh` (run by `validate.sh`) |
| HIGH and CRITICAL security findings | Trivy (`terraform-pr.yml`, on `terraform/`) |
| Plan reviewed before merge | Required check "Terraform PR summary" on `main` |

Reviewers still check what a tool cannot: module design, lifecycle choices, tags values and naming that reads well.
