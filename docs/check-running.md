# Check nothing is running

Lists billable resources still running in eu-west-2 (NAT gateways, Elastic IPs, load balancers, EKS clusters, EC2, unattached EBS volumes, RDS databases) with their environment and uptime. It runs by itself after each destroy, for that environment only, and you can run it any time to check spend.

GitHub: Actions → **Check nothing is running** → Run workflow (from main). The list shows on the run's summary page. The run fails if anything is still running.

The Prometheus disks are kept after a destroy, so the check lists them and fails until they are deleted.

Locally:

    AWS_PROFILE=<your-profile> bash scripts/check-running.sh dev

Use `dev`, `prod` or nothing for both. The workflow uses a read-only role, and the script never deletes anything. To check another resource type, add a function and one line to `CHECKS` in `scripts/check-running.sh`.
