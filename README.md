# linkly-platform
Core Terraform: VPC, EKS, IAM, NAT, Core add-ons

Applied changes are recorded in [docs/infra-changelog.md](docs/infra-changelog.md).

# Pre-commit

Runs the same checks as the PR pipeline on your laptop, before you commit.

## Quick setup

```bash
brew install pre-commit tflint checkov actionlint
pre-commit install
pre-commit run --all-files
```

After `pre-commit install`, the checks run on every `git commit`. If a check fixes a file, add it and commit again.

## Checks

| Check | What it does |
|---|---|
| trailing-whitespace | Removes spaces at the end of lines |
| end-of-file-fixer | Makes every file end with a new line |
| check-merge-conflict | Blocks files with merge conflict markers |
| no-commit-to-branch | Blocks commits straight to main |
| terraform_fmt | Formats Terraform files |
| terraform_validate | Checks the Terraform is valid |
| terraform_tflint | Finds Terraform mistakes, using `.tflint.hcl` |
| terraform_checkov | Security scan of the Terraform, using `.checkov.yml` |
| checkov (github_actions) | Security scan of the workflow files |
| actionlint | Checks workflow files for errors |
| gitleaks | Blocks secrets like AWS keys and tokens |
