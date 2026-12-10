# Apply pipeline

When a PR that changes `terraform/` is merged to `main`, this pipeline applies it to AWS. Nobody runs `terraform apply` from a laptop. The PR checks and plan (see `terraform-pr.yml`) happen before the merge. This pipeline does the apply after it.

The files are `.github/workflows/terraform-apply.yml`, `scripts/apply.sh` and `scripts/post-apply-comment.js`.

## What happens on a merge

The workflow has two jobs that do the work, dev first and then prod. Prod only starts if the dev job succeeded.

| Step | What it does |
| --- | --- |
| Check this is the latest commit | Stops if a newer commit has landed on `main` |
| Log in to AWS | Uses the `github-actions-pipeline` role through OIDC, with no stored keys |
| Terraform init | Connects to the state in S3. Retried if AWS or GitHub has a temporary problem |
| Check the environment has resources | Stops if nothing is built in this environment |
| Terraform plan | Saves the plan to a file and writes it in the run summary |
| Terraform apply | Applies that same saved plan file. Skipped if the plan has no changes |

A last job posts one comment on the merged PR with the result and a log link for each environment.

The PR checks are not run again. The ruleset on `main` already needs "Terraform PR summary" to pass and the branch to be up to date, so what is on `main` is what was reviewed.

## Dev and prod build separately

Each environment has its own code and its own state, so each one builds or skips on its own.

Example: dev and prod each already have an S3 bucket. A PR adds security groups to prod only. After the merge, dev finds no changes and builds nothing. Prod plans the security groups, applies them, and the comment shows "applied".

The only links between them:

- Prod starts only after the dev job succeeds. Skipping because dev is empty counts as success.
- A failed dev job stops prod from starting.
- A run for an old commit skips both.

## Why each safeguard is there

### It applies the saved plan

The plan is saved to a file and then applied. AWS gets exactly what that plan showed. Nothing can change between the plan and the apply.

### One apply at a time

Merges can land close together. Terraform keeps a record of what it has built (the state) and puts a lock on it while it works. If two applies ran together, they would fight over that record. A queue (`concurrency`) makes the second one wait. GitHub keeps only one waiting run, and a newer one replaces an older one. That is fine, because every run applies all of `main`, so nothing is lost.

### Old runs are skipped (the stale check)

`main` is the master plan for AWS. A run builds AWS to match the version of `main` it was started for.

Example:

1. Monday: a PR "make the queue small" merges. Its apply fails with a temporary AWS error.
2. Tuesday: a PR "make the queue large" merges and applies. AWS now has a large queue.
3. Wednesday: someone clicks "Re-run" on Monday's run. That run still has Monday's code, so it would make the queue small again and undo Tuesday's change.

To stop this, the first step of each job asks GitHub for the latest commit on `main` and compares it with the commit the run is for. If they differ, nothing is applied and the run says why.

The question is asked inside each job, not in a separate job. "Re-run failed jobs" only re-runs the jobs that failed and reuses the old result of the ones that passed. A separate check job would keep its Monday answer ("latest") and be skipped on Wednesday. Asking inside the job means it is asked again every time.

### What "empty" means

We tear dev down between sessions to save money. If a merge landed while dev is down, `main` would still describe everything, including EKS and NAT gateways, and the pipeline would rebuild it. So after init, a merge checks the environment's state, which is the record of what is built in AWS. If the state is empty, that environment is skipped.

"Empty" means nothing is built, not that the code is empty. The pipeline cannot tell "this is the first resource, build it" from "we tore this down on purpose". Both look the same: the code has resources and the state is empty. So it does not guess. A person starting a manual run is the signal to build.

This means the first resource in an empty environment needs one manual run. After that, something is built, and merges apply on their own until the next teardown.

### The job stops after 50 minutes

The AWS login lasts 1 hour and cannot be renewed. If a job ran longer, the login could run out in the middle of an apply. A 50-minute limit makes the job end first.

## Run it by hand

Use this to bring an environment back up, or to apply everything waiting on `main`.

1. If bootstrap was torn down, apply it first by hand with SSO. The pipeline cannot do this, because it needs the role that bootstrap creates. See `terraform/bootstrap/README.md`.
2. In GitHub, open **Actions**, then **Terraform apply**, then **Run workflow**, and choose `main`.
3. A manual run ignores the empty check, so it builds everything `main` describes. It does not post a PR comment. Read the results in the run summary.

A manual run is the "yes, build it" signal. A merge has to guess whether you want an empty environment built, but a person clicking "Run workflow" can only mean "build it now".

Once the state has resources in it, merges apply on their own again.

A manual run only works on `main`. The AWS role does not trust any other branch.

## When a run fails

AWS may be partly changed. Terraform keeps what it created, and there is no automatic undo. A re-run plans again and carries on from where it stopped.

| What you see | What to do |
| --- | --- |
| The AWS login failed | Check that the apply role exists and that bootstrap is up |
| Init or plan failed with a timeout or rate limit | Use "Re-run failed jobs" |
| Apply failed with a timeout or rate limit | Use "Re-run failed jobs". It plans again and carries on |
| Apply failed with another error | Read the error in the run summary and fix it with a new reviewed PR |
| "Error acquiring the state lock" | See the next section |

A re-run is safe on an old run. If a newer commit has landed on `main`, it skips itself.

## Clear a stuck state lock

A lock gets stuck only if a run is killed before Terraform can release it, for example by a timeout. The next run then fails with "Error acquiring the state lock".

1. **Check no apply is running.** In GitHub, open **Actions**, then **Terraform apply**, and look for runs that are In progress or Queued. Clearing a lock during a live apply could let two things write the state at once.
2. **Check the lock is old.** Open the failed run's log. The error shows the lock ID, who holds it and when it was created. If it was created longer ago than the 50-minute job limit, the run that held it is gone.
3. **Remove the lock.** Log in with SSO, then run the following for the environment with the problem (use `prod` for prod):

   ```bash
   aws sso login --profile <profile-name>
   export AWS_PROFILE=<profile-name>
   terraform -chdir=terraform/environments/dev init
   terraform -chdir=terraform/environments/dev force-unlock <ID>
   ```

   `force-unlock` deletes the lock file in the state bucket. It does not change the state or AWS. Terraform asks you to confirm, and the ID has to match, so you cannot remove the wrong lock by accident.
4. **Re-run the failed job.** It plans again and finishes what was missing.

If a re-run says a resource "already exists", the run died after AWS created it but before Terraform recorded it. Import the resource into the state with `terraform import`, then re-run.

## The comment on the merged PR

| Result | Meaning |
| --- | --- |
| applied | The plan had changes and they were applied |
| no changes to apply | The plan found nothing to change |
| skipped, nothing is built there | The environment's state is empty, so it was not rebuilt |
| **FAILED** at (step) | That step failed. See the log and "When a run fails" |
| did not run | An earlier environment failed, so this one never started |

A run for an old commit posts nothing, so it cannot overwrite the comment from the run that was current.

## Do not change

- Do not add `environment:` to an apply job. It changes the OIDC subject and AWS would refuse the login.
- Keep the job timeout under 1 hour, the length of the AWS login.
- Bootstrap is never applied by this pipeline. It is applied by hand with SSO and recorded in `docs/infra-changelog.md`.
