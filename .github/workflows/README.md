# Workflows

The pipelines that update, deploy to and look after the Linkly platform. They make every change follow the same reviewed path, with a record of who approved it.

## How it works

1. A pull request runs the checks and posts a plan for dev, prod and repositories.
2. Merging a dev service request updates dev and its repository.
3. New service images are checked and deployed to dev.
4. An approved promotion puts the same image into prod.

## What's inside

**Check and apply**

| Workflow | Starts when | What it does |
| --- | --- | --- |
| `terraform-pr.yml` | A pull request is opened or updated | Checks the code, scans it and posts the plans |
| `terraform-apply-dev.yml` | Dev, catalogue or shared module changes on `main`, or by hand | Updates dev |
| `terraform-apply-repositories.yml` | Dev service files, repository code or ECR push role changes on `main`, or by hand | Creates and sets up service repositories |
| `terraform-apply-prod.yml` | By hand | Updates prod with code already applied to dev |

**Deploy services**

| Workflow | Starts when | What it does |
| --- | --- | --- |
| `deploy-services.yml` | One service on an image push, all services after dev apply or a manual run | Verifies images and deploys them to dev |
| `promote-service-prod.yml` | Prod service JSON changes on `main`, or by hand | Creates the service's prod resources and deploys its image |

**Look after the platform**

| Workflow | Starts when | What it does |
| --- | --- | --- |
| `terraform-destroy-dev.yml` | By hand, with a typed confirmation | Removes dev |
| `terraform-destroy-prod.yml` | By hand, with a typed confirmation | Removes prod |
| `check-running.yml` | After a removal, or by hand | Lists anything still running that costs money |
| `recover-tailscale-router.yml` | By hand | Rebuilds the router that connects us to a private cluster |
| `oidc-test.yml` | By hand | Confirms the limits on the pipeline role work |

## How to use it

Open **Actions**, choose the workflow, select **Run workflow** and keep the branch as `main`.

## Good to know

- **Reviewed plans.** Each apply uses the exact plan saved in the same run.
- **One change at a time.** Applies, deployments and removals for dev and prod wait in one queue.
- **Dev comes first.** Prod checks that the latest successful dev run covers the current dev and shared inputs.
- **Read-only pull requests.** Plans use a separate AWS role that cannot change infrastructure.
- **Safe retries.** Temporary errors are retried while planning, and an older run cannot overwrite newer code.

## Learn more

- [How a pull request is checked](../../docs/pr-pipeline.md)
- [How changes reach AWS](../../docs/apply-pipeline.md)
- [Check nothing is running](../../docs/check-running.md)
- [Recover a Tailscale router](../../docs/runbooks/recover-tailscale-router.md)
- [ADR-0003: trunk-based development](https://github.com/team-delta-golden-path/linkly-golden-path/blob/main/docs/adrs/0003-use-trunk-based-development-with-protected-main.md)
