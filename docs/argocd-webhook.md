# Argo CD GitHub webhook

Tells Argo CD about a push to `linkly-gitops` straight away, instead of waiting
for its 3 minute poll. If the webhook is missed, polling still syncs the change.

```
git push ──► GitHub ──► https://argocd.dev.delta.tm-ibrahimali.com/api/webhook
                                   │
                          Traefik gateway (HTTPS)
                                   │
                          Argo CD refreshes the app
```

Only `/api/webhook` is exposed publicly. The Argo CD UI stays private
(port-forward only). The route is defined in
`terraform/environments/dev/values/argocd.yaml`.

## Prerequisites

- The Traefik certificate comes from the Let's Encrypt **production** issuer.
  GitHub rejects the staging certificate.
- External Secrets Operator syncs the secret below into Argo CD
  (ADR-0009). The secret is never committed to git.

## Setup (by hand, once per environment)

1. Generate the secret. Don't paste it anywhere except the two places below.

   ```bash
   openssl rand -hex 32
   ```

2. Store it in Secrets Manager, at the path External Secrets can read:

   ```
   linkly/dev/platform/argocd-webhook-secret
   ```

3. In GitHub, open `linkly-gitops` > Settings > Webhooks > Add webhook:

   | Field | Value |
   |---|---|
   | Payload URL | `https://argocd.dev.delta.tm-ibrahimali.com/api/webhook` |
   | Content type | `application/json` |
   | Secret | the value from step 1 |
   | SSL verification | Enabled |
   | Events | Just the push event |

## Check it works

1. Push a commit to `linkly-gitops`.
2. In GitHub, open Webhooks > Recent Deliveries. The latest should be `200`.
3. In Argo CD, the app shows the new revision in under 60 seconds.

If the delivery fails:

| Symptom | Likely cause |
|---|---|
| TLS or certificate error | The issuer is still staging |
| `404` | The HTTPRoute is missing or the hostname is wrong |
| `400` | The secret in GitHub doesn't match the one in Secrets Manager |
| `200` but no sync | The pushed commit doesn't touch a path the app watches |
