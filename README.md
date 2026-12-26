# linkly-platform
Core Terraform: VPC, EKS, IAM, NAT, Core add-ons

Also the AWS resources each service asks for (queues, buckets, DynamoDB tables, Postgres), service repositories, the records that track service requests, and bootstrap.

Applied changes are recorded in [docs/infra-changelog.md](docs/infra-changelog.md).

## Pre-commit

Runs the same checks as the PR pipeline on your laptop, before you commit.

### Quick setup

    brew install pre-commit tflint trivy actionlint
    pre-commit install
    pre-commit run --all-files

After `pre-commit install`, the checks run on every `git commit`. If a check fixes a file, add it and commit again.

### Checks

| Check | What it does |
|---|---|
| trailing-whitespace | Removes spaces at the end of lines |
| end-of-file-fixer | Makes every file end with a new line |
| check-merge-conflict | Blocks files with merge conflict markers |
| no-commit-to-branch | Blocks commits straight to main |
| terraform_fmt | Formats Terraform files |
| terraform_validate | Checks the Terraform is valid |
| terraform_tflint | Finds Terraform mistakes, using `.tflint.hcl` |
| terraform_trivy | Security scan of the Terraform (HIGH and CRITICAL) |
| actionlint | Checks workflow files for errors |
| gitleaks | Blocks secrets like AWS keys and tokens |


## Check nothing is running

Lists billable resources still running in eu-west-2 (NAT gateways, Elastic IPs, load balancers, EKS clusters, EC2, unattached EBS volumes, RDS databases) with their environment and uptime. It runs by itself after each destroy, for that environment only, and you can run it any time to check spend.

GitHub: Actions → **Check nothing is running** → Run workflow (from main). The list shows on the run's summary page. The run fails if anything is still running.

The Prometheus disks are kept after a destroy, so the check lists them and fails until they are deleted.

Locally:

    AWS_PROFILE=<your-profile> bash scripts/check-running.sh dev

Use `dev`, `prod` or nothing for both. The workflow uses a read-only role, and the script never deletes anything. To check another resource type, add a function and one line to `CHECKS` in `scripts/check-running.sh`.
