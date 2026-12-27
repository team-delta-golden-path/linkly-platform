# Module notes

Details about individual modules that are not obvious from the code.

## postgres

- **Cost:** unlike SQS and DynamoDB, a database runs (and costs money) 24/7, plus storage and backups. Dev databases are destroyed with the dev environment.
- **Storage:** starts at 20 GB. AWS adds more when free space drops to 10%, up to 100 GB. It never shrinks back.
- **TLS:** Postgres 17 on RDS has `rds.force_ssl = 1` by default, so connections must use TLS.
- **Password:** the secret is named `rds!db-...` by RDS, which External Secrets' `linkly/<env>/platform/*` scope can't read. Services read it directly with `policy_json` through their Pod Identity role.
- **Protection:** deletion protection and the final snapshot are off in dev and prod, because we destroy the environments often to save cost. Turn them on for a long-lived prod. The same goes for point-in-time recovery in `dynamodb`.

## ecr

Each repository keeps the newest `tagged_images_to_keep` tagged images and older ones expire. Untagged entries (cosign signatures, SBOM attestations and image index manifests) are never expired, because removing them would break images and signature verification.

## route53

Creates the Route 53 hosted zone every Linkly service's address sits under, for example `<service>.delta.tm-ibrahimali.com`. The parent domain lives in a separate AWS account, so its NS records pointing at this zone are added by hand and logged in `docs/infra-changelog.md`. The zone is protected from destroy because it lives in bootstrap, which is never torn down, and recreating it would change its name servers and break delegation. Costs about $0.50 a month.

## github-oidc

- Only one GitHub OIDC provider can exist in an AWS account.
- Our org uses GitHub's immutable OIDC subject (`repo:org@orgId/repo@repoId:...`), so repo IDs are needed. Get one with `gh api repos/<org>/<repo> --jq .id`.
- To restrict the pipeline further, add a `Deny` statement to the boundary policy in `main.tf`.
