# Apply pipeline

Five workflows apply Terraform. Nobody runs `terraform apply` for dev or prod from a laptop. The PR checks and plan (see `terraform-pr.yml`) happen before the merge.

| Workflow | When it runs | What it applies |
| --- | --- | --- |
| Terraform apply (dev) | Every push to `main`, or by hand | `terraform/environments/dev` |
| Terraform apply (repositories) | Every push to `main`, or by hand | `terraform/repositories` |
| Terraform apply (prod) | By hand only, once dev has been checked | `terraform/environments/prod` |
| Promote services (prod) | After a successful dev apply, only when an approved promotion is waiting, or by hand to retry | The prod resources for the promoted services |
| Recover Tailscale router | By hand only, when a router is lost | Only the router, in dev or prod |

The files are `.github/workflows/terraform-apply-dev.yml`, `terraform-apply-repositories.yml`, `terraform-apply-prod.yml`, `promote-service-prod.yml`, `recover-tailscale-router.yml`, `scripts/apply.sh` and `scripts/post-apply-comment.js`.

## How a change reaches AWS

When you add something, for example an S3 bucket, write it in both `terraform/environments/dev` and `terraform/environments/prod` in the same PR.

1. Open the PR. The plan checks run and show what would change in dev and prod.
2. After approval and merge, **Terraform apply (dev)** starts on its own and applies dev. It comments on the merged PR with the result.
3. Check dev. If you are happy, open **Actions**, then **Terraform apply (prod)**, then **Run workflow**, and choose `main`.
4. Prod runs the plan and apply steps and comments on the same PR.

The PR checks are not run again after the merge. The ruleset on `main` already needs "Terraform PR summary" to pass and the branch to be up to date, so what is on `main` is what was reviewed.

## Promotions apply to prod on their own

A promotion is a PR that changes `terraform/services/prod/`, for a new service or a new version of a live one. After it merges with 2 approvals and the dev apply succeeds, **Promote services (prod)** plans prod. It only creates queues, buckets, DynamoDB tables, Postgres databases, service permissions and log groups. If anything else would change, it stops, and a platform engineer runs **Terraform apply (prod)** first. It then puts the approved image into prod in `linkly-gitops`.

## The steps in each workflow

| Step | What it does |
| --- | --- |
| Check this is the latest commit | Stops if a newer commit has landed on `main` |
| Check dev has this code (prod only) | Stops unless dev has been applied with this code. See below |
| Log in to AWS | Uses the `github-actions-pipeline` role through OIDC, with no stored keys |
| Prepare orchestration records (dev only) | Records the progress of the service requests this run affects |
| Join the tailnet | Connects the runner to Tailscale so it can reach the private EKS API |
| Terraform init | Connects to the state in S3. Retried if AWS or GitHub has a temporary problem |
| Terraform plan | Saves the plan to a file and writes it in the run summary |
| Terraform apply | Applies that same saved plan file. Skipped if the plan has no changes |
| Report infrastructure readiness (dev only) | Marks the infrastructure as ready for those requests |

A last job posts one comment on the merged PR with the result and a log link.

Each environment has its own code and its own state, so each one applies only what is different in its own folder.

Example: dev and prod each already have an S3 bucket. A PR adds security groups to prod only. After the merge, dev finds no changes and applies nothing. After you start the prod workflow, it plans the security groups, applies them, and the comment shows "applied".

After a prod apply, **Refresh database settings (prod)** copies each database's current address and secret ARN into `linkly-gitops`. A rebuilt database gets a new secret, so without this the service keeps asking for the old one. It commits only if something changed.

## Why each safeguard is there

### Prod only gets code that dev has had

Starting the prod workflow applies whatever `main` is at that moment. Without a check, a second PR could merge while you are looking at dev, and prod would get both changes when only the first was ever checked.

The "Check dev has this code" step stops that. It finds the latest run of **Terraform apply (dev)** and checks two things:

- That run finished and succeeded. If dev failed, was cancelled, is still running, or has never run, prod stops.
- No Terraform code (anything under `terraform/` apart from bootstrap) has changed between the commit that dev was applied from and the commit prod is running for. If it has, dev has not had it yet and prod stops.

A merge that only changes docs does not block prod. The check looks at Terraform files, not at every commit.

When the check passes, the run summary says which commit dev was applied from, and the PR comment goes on that commit's PR.

### Both workflows only run from `main`

GitHub cannot hide other branches from the **Run workflow** dropdown. So the dev and prod jobs both have `if: github.ref == 'refs/heads/main'`, and a manual run from any other branch shows as skipped and does nothing. The AWS role also only trusts `main`, and the first script step checks the branch too.

### It applies the saved plan

The plan is saved to a file and then applied. AWS gets exactly what that plan showed. Nothing can change between the plan and the apply.

### One apply at a time

Merges can land close together. Terraform keeps a record of what it has built (the state) and puts a lock on it while it works. If two applies ran together, they would fight over that record. A queue (`concurrency`) makes the second one wait. It uses `queue: max`, so waiting runs line up and a newer one does not replace an older one.

The dev and prod apply, destroy, promote and deploy workflows and "Recover Tailscale router" share one queue, so none of them can overlap. The repositories apply has its own queue.

### Old runs are skipped (the stale check)

`main` is the master plan for AWS. A run builds AWS to match the version of `main` it was started for.

Example:

1. Monday: a PR "make the queue small" merges. Its apply fails with a temporary AWS error.
2. Tuesday: a PR "make the queue large" merges and applies. AWS now has a large queue.
3. Wednesday: someone clicks "Re-run" on Monday's run. That run still has Monday's code, so it would make the queue small again and undo Tuesday's change.

To stop this, the first step of each job asks GitHub for the latest commit on `main` and compares it with the commit the run is for. If they differ, nothing is applied and the run says why.

The question is asked inside the job, not in a separate job. "Re-run failed jobs" only re-runs the jobs that failed and reuses the old result of the ones that passed. A separate check job would keep its Monday answer ("latest") and be skipped on Wednesday. Asking inside the job means it is asked again every time.

### Every run applies what `main` describes

Each run plans its environment from the code on `main` and applies the difference. If nothing changed, the plan is empty and nothing is applied. If something is missing in AWS that `main` describes, the plan creates it.

This means a merge rebuilds dev if it has been torn down. If dev was destroyed with the "Terraform destroy (dev)" workflow, the next push to `main`, even one that only changes docs, plans everything for dev again, including EKS and NAT gateways, and applies it. There is no check that stops this. A merge only reaches prod through an approved promotion, which stops if anything else would change. After "Terraform destroy (prod)", prod stays down until someone runs **Terraform apply (prod)** again.

### The job stops after 50 minutes

The AWS login lasts 1 hour and cannot be renewed. If a job ran longer, the login could run out in the middle of an apply. A 50-minute limit makes the job end first.

## Run dev by hand

**Terraform apply (dev)** can also be started from the Actions tab on `main`. It works the same as a merge: it plans dev from `main` and applies whatever is different. Use it to bring dev back after the destroy workflow, or to apply `main` on demand. A manual dev run does not post a PR comment. Read the results in the run summary.

If bootstrap was torn down, apply it first by hand (see `terraform/bootstrap/README.md`). The pipeline cannot do this, because it needs the role that bootstrap creates.

## Destroy prod

Prod is torn down by hand once a test is finished, so it does not run up the bill. Open **Actions**, then **Terraform destroy (prod)**, then **Run workflow**, choose `main` and type `destroy-prod`.

It joins the tailnet first, because the prod EKS API is private. It then checks the code, saves a destroy plan, writes it in the run summary, and destroys exactly that plan. **Check nothing is running** then runs by itself in the same run, for prod only. Kept Prometheus disks make it fail.

## When a run fails

AWS may be partly changed. Terraform keeps what it created, and there is no automatic undo. A re-run plans again and carries on from where it stopped.

| What you see | What to do |
| --- | --- |
| The AWS login failed | Check that the apply role exists and that bootstrap is up |
| "Check dev has this code" failed (prod) | Read the run summary. Fix or wait for dev, check it, then run prod again |
| Init or plan failed with a timeout or rate limit | Use "Re-run failed jobs" |
| Plan keeps timing out on the EKS API, and the router is offline in Tailscale | Follow [Recover a lost Tailscale router](runbooks/recover-tailscale-router.md) |
| Apply failed with a timeout or rate limit | Use "Re-run failed jobs". It plans again and carries on |
| Apply failed with another error | Read the error in the run summary and fix it with a new reviewed PR |
| "Error acquiring the state lock" | See the next section |

A re-run is safe on an old run. If a newer commit has landed on `main`, it skips itself.

If dev fails, prod is blocked until dev has been applied successfully with the same code, so the fix goes through dev first.

## Clear a stuck state lock

A lock gets stuck only if a run is killed before Terraform can release it, for example by a timeout. The next run then fails with "Error acquiring the state lock".

1. **Check no apply is running.** In GitHub, open **Actions** and look at **Terraform apply (dev)**, **Terraform apply (prod)**, **Terraform destroy (dev)**, **Terraform destroy (prod)**, **Promote services (prod)** and **Recover Tailscale router** for runs that are in progress or Queued. Clearing a lock during a live apply could let two things write the state at once.
2. **Check the lock is old.** Open the failed run's log. The error shows the lock ID, who holds it and when it was created. If it was created longer ago than the 50-minute job limit, the run that held it is gone.
3. **Remove the lock.** Log in with `aws login`, then run the following for the environment with the problem (use `prod` for prod):

   ```bash
   aws login --profile <profile-name>
   export AWS_PROFILE=<profile-name>
   terraform -chdir=terraform/environments/dev init
   terraform -chdir=terraform/environments/dev force-unlock <ID>
   ```

   `force-unlock` deletes the lock file in the state bucket. It does not change the state or AWS. Terraform asks you to confirm, and the ID has to match, so you cannot remove the wrong lock by accident.
4. **Re-run the failed job.** It plans again and finishes what was missing.

If a re-run says a resource "already exists", the run died after AWS created it but before Terraform recorded it. Import the resource into the state with `terraform import`, then re-run.

## The comment on the merged PR

Dev and prod each post their own comment on the PR, so one does not overwrite the other.

| Result | Meaning |
| --- | --- |
| applied | The plan had changes and they were applied |
| no changes to apply | The plan found nothing to change |
| **FAILED** at (step) | That step failed. See the log and "When a run fails" |
| did not run | The job never started |

The dev comment ends with a reminder to check dev and then run prod. A run for an old commit posts nothing, so it cannot overwrite the comment from the run that was current.

## Do not change

- Do not add `environment:` to an apply job. It changes the OIDC subject and AWS would refuse the login.
- Keep the job timeout under 1 hour, the length of the AWS login.
- Keep the `if: github.ref == 'refs/heads/main'` on the dev and prod jobs.
- Bootstrap is never applied by this pipeline. It is applied by hand and recorded in `docs/infra-changelog.md`.

## How services reach dev

**Deploy services (dev)** runs after each dev apply, after repository setup, and whenever a service pushes an image to ECR. For each service in `terraform/services/dev` it does one of these:

- **New service:** deploys its first image.
- **Newer image in ECR:** checks the signature and SBOM, then deploys it. An image that fails the checks never ships, and the running version stays up. An image pushed less than 15 minutes ago may still be waiting for its signature, so that run only warns, and the run started by the signature deploys it. Settings a team added to the values file by hand are kept.
- **Last deploy failed or stopped half way:** tries again. To retry by hand, run **Deploy services (dev)** from the Actions tab.

One broken service does not stop the others. The run still goes red at the end and names the service.
