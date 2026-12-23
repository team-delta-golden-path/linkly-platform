## Tailscale setup (outside Terraform)

These live in the Tailscale admin console, not in this repo.

**Access controls.** Only tailnet members (the platform team) and pipeline runners (`tag:ci`) can reach the VPC, and only on 443 (EKS API) and 53 (DNS). The router's route is approved automatically, so a rebuild needs no clicks.

```hujson
{
  "tagOwners": {
    "tag:linkly-dev-router":  ["autogroup:admin"],
    "tag:linkly-prod-router": ["autogroup:admin"],
    "tag:ci":                 ["autogroup:admin"],
  },
  "autoApprovers": {
    "routes": {
      "10.1.0.0/16": ["tag:linkly-dev-router"],
      "10.0.0.0/16": ["tag:linkly-prod-router"],
    },
  },
  "grants": [
    {
      "src": ["autogroup:member", "tag:ci"],
      "dst": ["10.1.0.0/16", "10.0.0.0/16"],
      "ip":  ["tcp:443", "udp:53", "tcp:53"],
    },
  ],
}
```

**OAuth clients.** Each router joins with a Tailscale OAuth client secret, which does not expire. There is one client per environment, with only the Auth Keys (write) scope and only that environment's router tag. At boot, the router uses the secret to get a new ephemeral, pre-approved auth key.

| Environment | Tag | Secret in Secrets Manager |
| --- | --- | --- |
| dev | `tag:linkly-dev-router` | `linkly/dev/tailscale-oauth-client-secret` |
| prod | `tag:linkly-prod-router` | `linkly/prod/tailscale-oauth-client-secret` |

The secrets are stored by hand (plaintext, the client secret only), never in the repo or Terraform state.

**Replacing a client secret.** There is no scheduled rotation. If a secret leaks, create a new OAuth client with the same scope and tag, paste its secret into the same Secrets Manager secret, then revoke the old client under Trust credentials. Check the Machines page for any router you don't recognise and remove it. The next rebuild uses the new secret.

**DNS.** Both EKS APIs are private only (dev TEAMDELTA-94, prod TEAMDELTA-90), so the cluster hostname resolves to its private IPs from anywhere, and all kubectl and Helm traffic to the cluster goes through the router. You need to be connected to the tailnet to reach the API. On Linux, run `sudo tailscale set --accept-routes` once (macOS and Windows accept routes by default, and the GitHub Action passes `--accept-routes`). On the first apply, `terraform_data.wait_for_tailscale` in each environment's `helm.tf` waits (up to about 10 minutes) until the API can be reached through the router before any Helm release is installed. Some home routers drop DNS answers that point to private addresses, so the cluster hostname shows "no such host". To avoid that, the tailnet has split DNS sending `eu-west-2.eks.amazonaws.com` lookups to `1.1.1.1`, restricted to that domain only, with Override local DNS off. We don't point split DNS at a VPC's own DNS server (`10.x.0.2`), because that breaks whenever the VPC is torn down.