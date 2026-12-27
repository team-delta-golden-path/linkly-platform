# PR pipeline

When a pull request is opened against `main`, this pipeline checks the Terraform and shows what it would change in AWS. It never changes AWS. The apply happens after the merge (see `apply-pipeline.md`).

The files are `.github/workflows/terraform-pr.yml`, `scripts/validate.sh`, `scripts/standards.sh`, `scripts/plan.sh`, `scripts/run-with-retry.sh`, `scripts/gate.sh`, `scripts/post-plan-comment.js`, `scripts/post-status-comment.js` and `scripts/comment-helpers.js`.

## What happens on a PR

The workflow starts on every pull request that targets `main`. Four checks run side by side. The plan only starts once all four have passed. A last job always runs and reports.

| Job | What it does |
| --- | --- |
| Terraform fmt | Fails if any file under `terraform/` is not formatted (`terraform fmt -check`) |
| Terraform validate | Runs `terraform validate` on every environment, `bootstrap` and every module, then the repo's standards checks |
| TFLint | Lints every Terraform folder using `.tflint.hcl`. Fails on notices and warnings too |
| Trivy | Security scan of `terraform/`. Fails on any HIGH or CRITICAL finding |
| Plan (dev), Plan (prod) and Plan (repositories) | Run only after the four checks pass. Plan each one and post the plan on the PR |
| Terraform PR summary | Always runs. Posts one status comment and passes or fails the PR |

The checks need no AWS access and no state. Only the plan jobs log in to AWS.

## What each check looks at

### Validate

`scripts/validate.sh` goes through `environments/dev`, `environments/prod`, `bootstrap`, `repositories` and every folder in `modules/`. For each one it runs `terraform init -backend=false` (so no state is needed) and then `terraform validate`. A failure in one folder does not stop the others, so one run shows every broken folder.

It then runs `scripts/standards.sh`, which checks the rules from `docs/terraform-standards.md` that TFLint cannot:

| Rule | Check |
| --- | --- |
| Use `for_each`, not `count` | Fails on any `count =` |
| Data sources live in `data.tf` | Fails on a `data` block in any other file |
| Locals live in `locals.tf` | Fails on a `locals` block in any other file |
| No `ignore_changes = all` | List the attributes instead |
| `prevent_destroy` only in `terraform/bootstrap` | Everything else is torn down between sessions (ADR-0001) |

Each finding is shown against its file and line in the PR.

### TFLint

The AWS rule set is downloaded first, with the same retry as the plan, because the download can fail for temporary reasons. Then `tflint --recursive` checks every folder against `.tflint.hcl`.

### Trivy

Trivy scans `terraform/` for security problems. If a finding has to stay, add a justified `#trivy:ignore:<id>` comment next to it and explain why in the PR description.

## The plan

The plan job runs three times: dev, prod and repositories. They are independent (`fail-fast: false`), so a failure in one does not cancel the others. The repositories plan does not join the tailnet.

| Step | What it does |
| --- | --- |
| Log in to AWS | Uses the `github-actions-pipeline-plan` role through OIDC, with no stored keys. This is a different role from the one the apply uses |
| Terraform init and plan | `scripts/plan.sh` runs init then plan. Temporary failures are retried |
| Post the plan on the PR | Posts or updates one comment per environment |
| Fail if the plan failed | Fails the job unless the plan finished with no changes or with changes |

`plan.sh` always exits 0, even when Terraform fails. This is on purpose. It writes the stage that ran and the exit code to the job outputs, the comment is posted, and only then does the last step fail the job. Without this, a failed plan would stop the job before anyone could read why.

| Exit code | Meaning | Passes? |
| --- | --- | --- |
| 0 | No changes | Yes |
| 2 | Changes to review | Yes |
| 1 | Permanent failure. Retrying will not help | No |
| 75 | Temporary failure that was still happening after 3 retries | No |

The plan runs with `-lock=false`, so a PR plan never holds the state lock and cannot block an apply.

### Retries

`scripts/run-with-retry.sh` runs a command and looks at its output if it fails. If the output matches a known temporary problem (timeouts, connection resets, HTTP 429 and 5xx, throttling), it waits 10, 30 and 90 seconds and tries again, up to 3 retries. Any other failure stops straight away, because retrying a code error only wastes time.

### The plan comment

Each environment has one comment, found by a hidden marker (`terraform-plan:dev`, `terraform-plan:prod` or `terraform-plan:repositories`). A new push updates the same comment, so the PR does not fill up with old plans.

- The full plan is inside a "Show full output" fold. It is cut at 60,000 characters to fit in a comment, with a link to the full log.
- On failure, the top of the comment shows the failed step, the first 12 lines from the first `Error` and a next action: re-run the failed jobs for a temporary failure, or fix the code and push for a permanent one.

## The summary

The summary job runs unless the run was cancelled, so a failed check still gets a result on the PR. It does two things:

1. **Posts the status comment.** One comment with a row for each check (passed, FAILED or did not run), a link to each job's log and a "What to do next" list. The comment says what to do for each failure, for example `terraform fmt -recursive` for a formatting failure.
2. **Passes or fails the PR.** `scripts/gate.sh summary` checks that fmt, validate, TFLint, Trivy and the plan job all succeeded. A skipped job counts as a failure. If the plan did not run because a check failed, the PR fails because of that check.

"Terraform PR summary" is the one check the ruleset on `main` requires. Because it only passes when every other job passed, it stands in for all of them.

## Old results never overwrite new ones

Pushes can come quickly, and a slow old run could finish after a newer one. Two things stop it:

- **Cancel on a new push.** The workflow uses `concurrency` with `cancel-in-progress: true` for each PR, so a new push cancels the run for the old commit.
- **Latest commit check.** Before posting either comment, the scripts ask GitHub for the PR's current head commit. If it is not the commit this run was for, nothing is posted.

A cancelled run posts nothing, so the comments always come from the newest commit that finished.

## What stops a bad merge

These rules are on `main` (checked in the repo's rulesets):

| Rule | Detail |
| --- | --- |
| Pull request required | 1 approval, squash merge only, resolve every conversation |
| Promotions need 2 approvals | Any PR that changes `terraform/services/prod/` needs 2 approvals from the `delta` team. Nobody can bypass this |
| Approval is fresh | New pushes dismiss earlier approvals and the person who pushed last cannot be the one to approve |
| "Terraform PR summary" must pass | The branch must also be up to date with `main` |
| No deleting `main`, no force pushes | |

`CODEOWNERS` requests a review from every team member on every PR. One approval from someone other than the author is enough (ADR-0003).

The ruleset that requires "Terraform PR summary" lists one bypass: the repository admin role, and only through a pull request.

## Run the checks on your laptop

Run these before pushing to see the same results:

    terraform fmt -recursive terraform
    bash scripts/validate.sh
    tflint --init && tflint --recursive --config="$PWD/.tflint.hcl" --minimum-failure-severity=notice

`pre-commit` runs these checks on every commit. Set it up once:

    brew install pre-commit tflint trivy actionlint
    pre-commit install
    pre-commit run --all-files

If a check fixes a file, add it and commit again.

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

## When a run fails

| What failed | What to do |
| --- | --- |
| fmt | Run `terraform fmt -recursive` and push |
| validate | Fix the error in the log. It is a code problem, so retrying will not help |
| TFLint | Fix the finding, or disable the rule in `.tflint.hcl` with a reason |
| Trivy | Fix the finding, or add a justified `#trivy:ignore:<id>` comment |
| Plan, permanent (code 1) | Read the reason in the plan comment, fix the code and push |
| Plan, temporary (code 75) | Click "Re-run failed jobs". The pipeline already retried 3 times, so if it keeps failing tell a platform engineer |
| Plan did not run | A check failed first. Fix that check. Any plan comment on the PR is from an earlier commit |
| No plan comment at all | The job failed before planning, for example at the AWS login. Check the log and the role ARN in the workflow |

## Do not change

- Keep the job named `Terraform PR summary`. The ruleset on `main` requires that exact name.
- Keep `plan.sh` exiting 0. The comment depends on it.
- Keep `-lock=false` on the PR plan.
- Do not give the plan role apply permissions. Only the apply pipeline changes AWS.
