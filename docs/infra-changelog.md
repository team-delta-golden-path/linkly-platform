# Infrastructure change log

A record of every change applied to Linkly's AWS account, so we can always answer who asked, who approved, what changed and how it was applied.

Linkly's head of security wants "every change to AWS reviewed and on record". Changes applied by the pipeline are already on record in the PR and the GitHub Actions run, so they only need a line here when something unusual happens. **Anything applied by hand from a laptop (for example bootstrap) must be added here in the same PR, or straight after.**

## How to add an entry

Add a row at the top of the table. Keep it to one line.

| Column | What to write |
| --- | --- |
| Date | `YYYY-MM-DD HH:MM` (UK time) |
| Who applied | Name of the person, or `pipeline` |
| What changed | Short description, with the Terraform root (`bootstrap`, `environments/dev`, `environments/prod`) |
| How | `local + SSO` or `pipeline` |
| PR / run | Link to the PR and, for the pipeline, the Actions run |
| Approved by | Who approved the PR |

## Log

| Date | Who applied | What changed | How | PR / run | Approved by |
| --- | --- | --- | --- | --- | --- |
| 2026-12-06 (by 19:57) | Roman | `bootstrap`: GitHub OIDC provider, pipeline role and permissions boundary created | local + SSO | linkly-golden-path #22 | Ibrahim |
| 2026-12-04 09:31 | Salem | `bootstrap`: Terraform state buckets `linkly-dev-tfstate` and `linkly-prod-tfstate` created, then state migrated to S3 | local + SSO, applied before the PR was reviewed | linkly-golden-path #18 (merged 2026-12-05) | Ibrahim |
| 2026-12-09 14:43 | Ibrahim | `bootstrap`: `test-repo` added to the ECR push role trust for TEAMDELTA-66 testing (to be removed after) | local + SSO | linkly-platform #22 | Roman |
| 2026-12-09 19:29 | Ibrahim | `bootstrap`: ECR push role (`github-actions-ecr-push`) trust limited to `main` only (`:*` → `:ref:refs/heads/main`), `linkly-golden-path` and `linkly-gitops` removed, leaving `linkly-service-template` and `test-repo` | local + SSO, applied before the PR was reviewed | linkly-platform #23 | Mo Sayed |
| 2026-12-10 18:53 | Ibrahim | `bootstrap`: ECR repository `linkly-service-template` created (immutable tags, scan on push, `prevent_destroy`, lifecycle policy keeping the newest 50 tagged images), and `test-repo` removed from the ECR push role trust | local + SSO | linkly-platform #23 | Mo Sayed |
| 2026-12-10 19:01 | Ibrahim | `bootstrap`: `test-repo` removed from the ECR push role (`github-actions-ecr-push`) trust after TEAMDELTA-66 testing, leaving only `linkly-service-template` (main only) | local + SSO | linkly-platform #23 | Mo Sayed |
| 2026-12-14 10:34 | Ibrahim | `bootstrap`: Route 53 hosted zone `delta.tm-ibrahimali.com` created (`prevent_destroy`) with a temporary `test.delta.tm-ibrahimali.com` TXT record to check delegation; `delta` NS record added by hand in the `tm-ibrahimali.com` zone (Ibrahim's personal AWS account) | local + aws login (zone), NS record (console) | linkly-platform #36 | Roman |
| 2026-12-14 11:11 | Ibrahim | `bootstrap`: temporary `test.delta.tm-ibrahimali.com` TXT record removed after delegation was confirmed (`dig` returned `"delegation-ok"`) | local + aws login | linkly-platform #38 | Mohammed Salem |
| 2026-12-16 10:15 | Ibrahim | Secrets Manager: `linkly/dev/tailscale-auth-key` created by hand (Tailscale auth key for the dev subnet router, TEAMDELTA-98) | console | linkly-platform #59 | Mo Sayed |
| 2026-12-18 18:29 | Ibrahim | Tailscale access controls: `tag:linkly-prod-router` added, `10.0.0.0/16` route auto-approved for it, and tailnet members and `tag:ci` allowed to reach `10.0.0.0/16` on 443 and 53 (TEAMDELTA-90) | Tailscale admin console | linkly-platform #81 | Mo Sayed |
| 2026-12-18 18:37 | Ibrahim | Secrets Manager: `linkly/prod/tailscale-auth-key` created by hand (Tailscale auth key for the prod subnet router, TEAMDELTA-90) | console | linkly-platform #81 | Mo Sayed |
| 2026-12-19 17:44 | Ibrahim | Secrets Manager: `linkly/dev/platform/argocd-repo-creds` created by hand (GitHub App `linkly-argocd-reader` credentials so Argo CD can read `linkly-gitops`, ADR-0009); new private key generated for the app | console | linkly-platform #88 | Mo Sayed |
| 2026-12-19 22:13 | Ibrahim | Secrets Manager: `linkly/prod/platform/argocd-repo-creds` created by hand (GitHub App `linkly-argocd-reader` credentials so prod Argo CD can read `linkly-gitops`, ADR-0009, TEAMDELTA-116); new private key generated for the app | aws cli | linkly-platform #90 | Roman |
| 2026-12-20 16:09 | Ibrahim | `bootstrap`: ECR repository `linkly-shortener` created (immutable tags, scan on push, `prevent_destroy`, lifecycle policy keeping the newest 50 tagged images) and `linkly-shortener` added to the ECR push role (`github-actions-ecr-push`) trust, main only (TEAMDELTA-119). First attempt as the IAM user failed on `iam:UpdateAssumeRolePolicy`, re-applied with PlatformAdmin | local + SSO | linkly-platform #93 | Mo Sayed |
| 2026-12-20 18:45 | Humdaan | Secrets Manager: `linkly/dev/platform/argocd-webhook-secret` created by hand (random secret shared by GitHub and Argo CD to sign webhook pushes, TEAMDELTA-117) | aws cli | linkly-platform #95 | Mo Sayed |
| 2026-12-20 18:45 | Humdaan | Secrets Manager: `linkly/prod/platform/argocd-webhook-secret` created by hand (same, for prod Argo CD, TEAMDELTA-117) | aws cli | linkly-platform #95 | Mo Sayed |
| 2026-12-22 18:19 | Mo Salem | `bootstrap`: ACM certificate for `*.delta.tm-ibrahimali.com` created, with its DNS validation record, so prod addresses no longer need "prod" in them | local + SSO | linkly-platform #112 | Mo Sayed |
| 2026-12-22 20:19 | Mo Salem | `bootstrap`: old ACM certificate for `*.prod.delta.tm-ibrahimali.com` and its DNS validation record deleted, as prod now uses `*.delta.tm-ibrahimali.com` | console | linkly-platform #114 | Mo Sayed |
| 2026-12-23 15:08 | Ibrahim | Tailscale OAuth clients created for the dev and prod subnet routers (Auth Keys write scope, one router tag each, TEAMDELTA-113) | Tailscale admin console | linkly-platform #121 | Mo Sayed |
| 2026-12-23 15:13 | Ibrahim | Secrets Manager: `linkly/dev/tailscale-oauth-client-secret` and `linkly/prod/tailscale-oauth-client-secret` created by hand (TEAMDELTA-113) | console | linkly-platform #121 | Mo Sayed |
| 2026-12-23 17:30 | Ibrahim | Old Tailscale router auth keys for dev and prod revoked, and `linkly/dev/tailscale-auth-key` and `linkly/prod/tailscale-auth-key` deleted from Secrets Manager with a 7-day recovery window (replaced by the OAuth clients, TEAMDELTA-113) | Tailscale admin console, AWS console | linkly-platform #123 | Mo Sayed |
| 2026-12-25 10:30 | Roman | Secrets Manager: `linkly/dev/platform/alertmanager-slack-webhook` and `linkly/prod/platform/alertmanager-slack-webhook` created by hand (Slack webhook for service alerts, TEAMDELTA-106) | aws cli | linkly-platform #134 | Mo Sayed |
| 2026-12-26 16:27 | Roman | Secrets Manager: `linkly/dev/platform/grafana-github` and `linkly/prod/platform/grafana-github` created by hand (GitHub login and admin password for Grafana, TEAMDELTA-138) | aws cli | linkly-platform #141 | Mo Sayed |
| 2026-12-26 16:39 | Mo Salem | `bootstrap`: database alerts topic and Slack connection created, and pipeline roles protected (TEAMDELTA-131, TEAMDELTA-136) | local + SSO | linkly-platform #133, #139 | Mo Sayed |
