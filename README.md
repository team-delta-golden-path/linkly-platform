<p align="center">
  <img src="assets/banner.png" alt="Linkly Platform" width="100%">
</p>

Everything Linkly's services run on: the AWS infrastructure, the Kubernetes clusters, and the pipelines that build and change them. It is all code, so every change is reviewed and an environment can be rebuilt from scratch.

## How it works

```mermaid
flowchart LR
    pr["Pull request"] --> plan["Checks and<br/>Terraform plan"]
    plan --> review["Reviewed<br/>and merged"]
    review --> dev["Dev updated<br/>automatically"]
    dev -- "Infrastructure: run by hand" --> prod["Prod updated"]
    dev -- "Services: promoted with two approvals" --> prod

    classDef path fill:#FFCE2E,stroke:#0A5C43,stroke-width:2px,color:#10261E
    classDef done fill:#0A5C43,stroke:#FFCE2E,stroke-width:2px,color:#FFFFFF
    class pr,plan,review,dev path
    class prod done
```

1. A developer requests a service with a form in [linkly-golden-path](https://github.com/team-delta-golden-path/linkly-golden-path). The request arrives here as a pull request.
2. The pipeline checks the change and posts a plan of what it would do in AWS. A teammate reviews and approves it.
3. After the merge, Terraform updates dev and creates the service's AWS resources and repository.
4. The service's repository builds, scans and signs its image.
5. This repo checks the signature and writes the new version to [linkly-gitops](https://github.com/team-delta-golden-path/linkly-gitops). Argo CD then deploys it to the cluster.
6. Prod is updated after two approvals, using the same image that ran in dev.

## What's inside

| Path | What it does |
| --- | --- |
| [`terraform/`](terraform/README.md) | Defines the AWS infrastructure and what runs in each cluster |
| [`terraform/bootstrap/`](terraform/bootstrap/README.md) | Holds the permanent foundations, such as state, logins and DNS |
| [`.github/workflows/`](.github/workflows/README.md) | Runs the pipelines that check, apply, deploy and promote |
| `scripts/` | Holds the steps the pipelines run |
| `docs/` | Holds the detailed guides, runbooks and change log |

## Good to know

- **Dev and prod are separate.** Each has its own network, cluster and Terraform state.
- **No stored AWS keys.** Pipelines log in to AWS with short-lived credentials.
- **Private clusters.** The Kubernetes APIs are only reachable through Tailscale.
- **Signed images only.** The clusters only run service images that our build workflow signed.
- **Costs stay visible.** Resources are tagged by team, and environments can be removed when they are not in use.

## Learn more

- [How a pull request is checked](docs/pr-pipeline.md)
- [How changes reach AWS](docs/apply-pipeline.md)
- [Terraform standards](docs/terraform-standards.md)
- [Architecture decisions](https://github.com/team-delta-golden-path/linkly-golden-path/tree/main/docs/adrs)
