# Terraform

All of Linkly's AWS infrastructure, written as code. It is split into separate parts, so each one can be changed or rebuilt without touching the others.

## How it works

1. `bootstrap` is set up once and stays in place. It creates what everything else depends on.
2. `environments/dev` and `environments/prod` build a network, an EKS cluster and the tools inside it, using the shared `modules`.
3. Each service has one JSON file in `services`. Terraform reads it and creates the resources that service asked for.
4. `repositories` creates each service's GitHub repository and its permission to publish images.

## What's inside

| Path | What it does | Applied by |
| --- | --- | --- |
| [`bootstrap/`](bootstrap/README.md) | Permanent foundations | An engineer, by hand |
| `environments/dev/` | The dev environment | Every merge to `main` |
| `environments/prod/` | The prod environment | A manual run, or an approved promotion |
| `repositories/` | Service repositories and image publishing roles | Every merge to `main` |
| `services/` | One file per service, for each environment | Read by the environments and `repositories` |
| `catalogue/` | The resources a developer can request | Read by the request form and the environments |
| `modules/` | Reusable building blocks | Used by the environments and `repositories` |

A service can request a queue, a storage bucket, a DynamoDB table or a Postgres database.

Each environment installs these tools in its cluster:

| Tool | What it does |
| --- | --- |
| Argo CD | Deploys services from Git |
| Traefik | Routes web traffic to services |
| cert-manager | Issues the certificates used inside the network |
| ExternalDNS | Creates each service's web address |
| External Secrets | Copies platform secrets from AWS into the cluster |
| Kyverno | Checks that service images are signed |
| Prometheus and Grafana | Collect metrics and show dashboards |
| Fluent Bit | Sends logs to CloudWatch |

## How to use it

To change dev or prod, open a pull request. The pipeline applies it after review.

To add a resource type developers can request, add it to `catalogue/resources.json` and connect its module in both environments.

## Good to know

- **Separate state.** Bootstrap, dev, prod and repositories each have their own state file, with versioning and locking.
- **Least access.** Each service gets its own AWS role, limited to its own resources.
- **Passwords stay out of code.** AWS creates and stores database passwords, and services read them with their own role.
- **Shared database server.** New services get their own database and login on one Postgres server, which keeps costs down.
- **Easy to compare.** Dev and prod use the same file layout, so their differences are clear.

## Learn more

- [Terraform standards](../docs/terraform-standards.md)
- [How changes reach AWS](../docs/apply-pipeline.md)
- [Module notes](../docs/module-notes.md)
- [Tailscale setup](../docs/tailscale-setup.md)
- [Gateway API upgrades](../docs/gateway-api-crds.md)
- [ADR-0001: EKS Auto Mode](https://github.com/team-delta-golden-path/linkly-golden-path/blob/main/docs/adrs/0001-keep-eks-auto-mode-and-tear-down-between-sessions.md)
- [ADR-0012: one AWS role per service](https://github.com/team-delta-golden-path/linkly-golden-path/blob/main/docs/adrs/0012-use-pod-identity-per-service.md)
