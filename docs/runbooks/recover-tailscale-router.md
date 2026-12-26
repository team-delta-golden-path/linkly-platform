# Recover a lost Tailscale router

Rebuilds the Tailscale router in dev or prod when it has died. The router is the only way to reach that environment's private EKS API, so without it `kubectl` and the Terraform pipeline both time out.

Live services keep running while the router is down, because users reach them through the load balancer. Expect the rebuild to take about 2 to 5 minutes, plus any time spent waiting in the queue.

## When to use it

- `kubectl` times out for everyone, in one environment.
- Terraform plan, apply or destroy times out trying to reach the EKS API.
- `linkly-dev-tailscale-router` or `linkly-prod-tailscale-router` is offline or missing on the [Machines page](https://login.tailscale.com/admin/machines) in Tailscale.

## Check first

These commands work without the router. Set the environment once, and use it for the rest of this page:

```bash
export AWS_PROFILE=<your-profile>
export AWS_REGION=eu-west-2
export TARGET=dev   # or prod
```

1. **Is it only you?** Run `tailscale status`. If it says Tailscale is stopped or logged out, run `tailscale up` and try `kubectl` again.
2. **Does the cluster exist?** If this says `ResourceNotFoundException`, the environment was torn down. Run **Terraform apply (dev)** or **Terraform apply (prod)** instead of this runbook.

   ```bash
   aws eks describe-cluster --name "linkly-eks-$TARGET" --query cluster.status --output text
   ```

3. **What state is the router in?**

   ```bash
   aws ec2 describe-instances \
     --filters "Name=tag:Name,Values=linkly-$TARGET-tailscale-router" \
     --query "Reservations[].Instances[].[InstanceId,State.Name,LaunchTime]" --output table
   ```

| EC2 state | Machines page | What to do |
| --- | --- | --- |
| Terminated, or no instance listed | Offline or missing | Follow the steps below |
| Stopped | Offline | Follow the steps below |
| Running for less than 5 minutes | Missing | Wait. It is still starting |
| Running for longer | Offline or missing | Follow the steps below |
| Running | Online | The router is fine, so the problem is somewhere else. Do not rebuild it |

If both routers are offline at once, check the [Tailscale status page](https://status.tailscale.com) before rebuilding anything.

## Steps

1. In GitHub, open **Actions** in `linkly-platform` and look for Terraform runs in progress. The recovery waits in the same queue, so a stuck run blocks it. Cancel a run that is stuck timing out on its plan. If a run is on its apply or destroy step, let it finish.
2. Open **Recover Tailscale router**, then **Run workflow**. Keep the branch as `main`, choose the environment and run it. Or from a terminal:

   ```bash
   gh workflow run recover-tailscale-router.yml --repo team-delta-golden-path/linkly-platform --ref main -f environment="$TARGET"
   ```

3. Wait for the run to finish. The plan in the run summary should show 1 to add, plus 1 to destroy if the old instance still existed.

## Verify

1. The run is green. Its last step only passes once the EKS API answers through the new router.
2. The new router is online on the Machines page. Its name can end in `-1` while Tailscale still lists the old one. That is harmless.
3. The nodes are listed as `Ready`:

   ```bash
   aws eks update-kubeconfig --name "linkly-eks-$TARGET"
   kubectl get nodes
   ```

4. Re-run any Terraform job that failed while the router was down.
5. Add a line to [the change log](../infra-changelog.md) saying when the router was lost and why, if you know.

## If it didn't work

Running the workflow again is safe. It only replaces the router, so there is nothing to roll back.

| What failed | What to do |
| --- | --- |
| Check the cluster exists | The environment was torn down. Run its normal Terraform apply |
| "Error acquiring the state lock" | Follow [Clear a stuck state lock](../apply-pipeline.md#clear-a-stuck-state-lock), then run the workflow again |
| Terraform plan or apply, with another error | Read the error in the run summary. If a secret was not found, check that `linkly/dev/tailscale-oauth-client-secret` or `linkly/prod/tailscale-oauth-client-secret` exists in Secrets Manager |
| Wait for the EKS API through the new router | The instance was built but did not join Tailscale. Read its startup log, as below |

The router has no SSH or Session Manager access, so read its startup log from AWS:

```bash
ROUTER_ID=$(aws ec2 describe-instances \
  --filters "Name=tag:Name,Values=linkly-$TARGET-tailscale-router" "Name=instance-state-name,Values=running" \
  --query "Reservations[0].Instances[0].InstanceId" --output text)
aws ec2 get-console-output --instance-id "$ROUTER_ID" --latest --output text | tail -n 60
```

| What the log shows | What to do |
| --- | --- |
| `curl` or `dnf` keeps failing | The router has no internet access. Check that the environment's NAT gateway is `available` in the VPC console |
| `get-secret-value` fails | The OAuth client secret is missing or was deleted. Store it again under the same name |
| `tailscale up` fails | The OAuth client was revoked or has the wrong tag. Follow "Replacing a client secret" in the [router module README](../../terraform/modules/tailscale-subnet-router/README.md), then run the workflow again |
| No errors, and the router is online | Its route may not be approved. On the Machines page, open the router, choose **Edit route settings** and approve the VPC range |

Still stuck? Ask Ibrahim Ali, who runs the Tailscale account, about anything in Tailscale. For AWS or Terraform, ask anyone in [CODEOWNERS](../../.github/CODEOWNERS).
