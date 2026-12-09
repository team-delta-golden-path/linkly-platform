# Infra PR pipeline

Every pull request into `main` runs the workflow in `.github/workflows/terraform-pr.yml`. It checks the Terraform code, shows what a change would do in AWS, and reports the result in one comment on the PR. The logic lives in `scripts/`. Added in TEAMDELTA-19, improved in TEAMDELTA-65.

## How it flows

```
PR opened or updated
   |
   +--> Terraform fmt ------+
   +--> Terraform validate -+
   +--> TFLint -------------+--> Plan (dev) ---+
   +--> Checkov ------------+    Plan (prod) --+--> Terraform PR summary
        (these four run at                           (always runs, posts the comment)
         the same time)
```

- The four checks start together, so the whole set takes as long as the slowest one.
- The plan starts only when all four pass. If a check fails, there is no plan for that commit.
- The summary always runs. It posts one comment (updated in place) and gives the single pass or fail result.
- A newer push cancels the run for the older commit, and an old run never overwrites a newer comment.

## The jobs

| Job | What it checks | Runs when | If it fails |
| --- | --- | --- | --- |
| Terraform fmt | Code follows the standard Terraform layout (`terraform fmt -check`) | Every push to the PR | Run `terraform fmt -recursive` and push. The log shows the diff. |
| Terraform validate | Each folder (`environments/dev`, `environments/prod`, `bootstrap`) is valid Terraform. No AWS access. | Every push to the PR | Fix the error in the log. Retrying will not help. |
| TFLint | Mistakes and bad practice that validate misses, using the Terraform and AWS rule sets. **Errors fail the job, warnings do not.** | Every push to the PR | Fix the finding, or disable that rule in `.tflint.hcl` with a reason. |
| Checkov | Security problems, using Checkov's own built-in checks. **Every failed check blocks**, except the findings already recorded in `terraform/.checkov.baseline`. | Every push to the PR | Fix the finding. If it must stay, add a justified skip in `.checkov.yml` and say why in the PR description. |
| Plan (dev), Plan (prod) | Runs `terraform plan` against the real state (it changes nothing) and posts the result on the PR. Needs AWS sign-in through OIDC. | Only after the four checks pass | Open the plan comment for the reason. A failure before the plan (such as AWS sign-in) shows in the job log. |
| Terraform PR summary | Collects every result into one comment and passes only if every job passed. A skipped job counts as a failure. | Always, unless the run was cancelled | Read the table in the comment. |

## Where to find out why something failed

1. Open the **Terraform PR checks** comment. Each row says passed, FAILED or did not run, and has a link to that job's log.
2. Click the link and expand the red step. The finding is at the bottom of the log.
3. For a timeout or a rate limit from GitHub, use **Re-run failed jobs**. The pipeline already retries temporary problems 3 times (10, 30 and 90 seconds).

## Tools and versions

- TFLint runs through the `terraform-linters/setup-tflint` action (pinned by commit), with TFLint v0.65.0 and the AWS rule set from `.tflint.hcl`. The module warnings about missing version constraints do not block until the module owners add them.
- Checkov runs through `bridgecrewio/checkov-action` (pinned by commit), configured by `.checkov.yml`.
- Checkov can filter by severity (block only HIGH and CRITICAL), but only with a Prisma Cloud API key. Without a key it silently passes, so we use the baseline instead. To refresh the baseline, run `checkov -d terraform --create-baseline` in a copy of the repo without `.checkov.yml`, and commit the new file.
- All actions are pinned to a commit SHA. The Terraform version is set once in the workflow (`TF_VERSION`).

## Review and apply

- The org rule on `main` needs a pull request with one approval from someone other than the author, and a new push dismisses an old approval. `.github/CODEOWNERS` requests review from the whole team.
- The pipeline only plans. It never applies.
- TODO(missing: second approver and apply-after-merge decision): this repo has no apply workflow today, and the team has not recorded whether apply-after-merge belongs to TEAMDELTA-19 or TEAMDELTA-40, or what the second approver does. Until that is decided, applies are run by hand (see `terraform/bootstrap/README.md`) and should be logged in `docs/infra-changelog.md`. Update this section when it is decided.

## Not yet in place

- TODO(missing: read-only plan role): the plan job signs in with the shared pipeline role. TEAMDELTA-64 and TEAMDELTA-62 move it to a read-only role.
- TODO(missing: required status check): "Terraform PR summary" is not yet a required check, so a red run does not stop the merge button. A follow-up ticket adds a repo ruleset for it.
