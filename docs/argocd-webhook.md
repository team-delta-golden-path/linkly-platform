# Argo CD GitHub webhook

Tells Argo CD about a push to `linkly-gitops` straight away, instead of waiting
for its 3 minute poll. If the webhook is missed, polling still syncs the change.

```
git push ──► GitHub ──► https://argocd.<env>.delta.tm-ibrahimali.com/api/webhook
                                   │
                          Traefik gateway (HTTPS)
                                   │
                  Argo CD checks the signature, then refreshes the app
```

`<env>` is `dev`. Prod has no environment in its address, so it uses
`https://argocd.delta.tm-ibrahimali.com/api/webhook`. Only `/api/webhook` is
exposed publicly. The Argo CD UI stays private (port-forward only). The route is
defined in `terraform/environments/<env>/values/argocd.yaml`.

## How the secret works

GitHub signs every push message with a shared secret. Argo CD checks the
signature and drops the message if it doesn't match. Without the secret anyone
could flood the public endpoint and make Argo CD re-check the repo non-stop.

The secret lives in three places, and is never in git:

| Where | What |
|---|---|
| Secrets Manager `linkly/<env>/platform/argocd-webhook-secret` | The master copy, created by hand |
| Cluster, `argocd-secret` key `webhook.github.secret` | Copied from Secrets Manager by an ExternalSecret in `argocd.yaml` (ADR-0009). Automatic, so it survives a rebuild |
| GitHub, `linkly-gitops` webhook settings | The same value, pasted in by hand |

The ExternalSecret uses `creationPolicy: Merge`. It adds one key to the
`argocd-secret` that the Argo CD chart creates. Don't change it to `Owner`,
which would replace the whole secret and wipe Argo CD's admin password.

## Prerequisites

- The load balancer has an issued ACM certificate that covers the webhook
  address. GitHub rejects certificates it doesn't trust.

## Setup (by hand, once per environment)

Dev and prod each get their own secret and their own webhook. Set `ENV` to
`dev` or `prod` first. Nothing here prints the secret.

1. Generate the secret, store it in Secrets Manager and copy it to the clipboard:

   ```bash
   ENV=dev
   SECRET=$(openssl rand -hex 32)
   aws secretsmanager create-secret --region eu-west-2 \
     --name linkly/$ENV/platform/argocd-webhook-secret --secret-string "$SECRET"
   printf %s "$SECRET" | clip.exe   # WSL. On Linux use xclip, on macOS pbcopy
   unset SECRET
   ```

2. In GitHub, open `linkly-gitops` > Settings > Webhooks > Add webhook and paste
   the secret from the clipboard:

   | Field | Value |
   |---|---|
   | Payload URL |  Dev: `https://argocd.dev.delta.tm-ibrahimali.com/api/webhook`. Prod: `https://argocd.delta.tm-ibrahimali.com/api/webhook` |
   | Content type | `application/json` |
   | Secret | the value from step 1 |
   | SSL verification | Enabled |
   | Events | Just the push event |

3. Log the new secret in `docs/infra-changelog.md`.

After a rebuild there is nothing to redo. Terraform recreates the ExternalSecret
and ESO copies the secret back. The Secrets Manager secret and the GitHub
webhook are not touched by a rebuild.

## Check it works

1. Push a commit to `linkly-gitops`.
2. In GitHub, open Webhooks > Recent Deliveries. The latest should be `200`.
3. In Argo CD, the app shows the new revision in under 60 seconds.

If the delivery fails:

| Symptom | Likely cause |
|---|---|
| TLS or certificate error | The ACM certificate on the load balancer doesn't cover the webhook address |
| `404` | The HTTPRoute is missing or the hostname is wrong |
| `400` | The secret in GitHub doesn't match the one in Secrets Manager |
| `200` but no sync | The pushed commit doesn't touch a path the app watches |
| `400` for every delivery after a rebuild | The ExternalSecret hasn't synced. Run `kubectl -n argocd get externalsecret argocd-webhook-secret`, it should say `SecretSynced` |
