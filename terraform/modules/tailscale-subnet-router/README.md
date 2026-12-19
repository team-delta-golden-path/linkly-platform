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

**Auth key.** Reusable, ephemeral, pre-approved, tagged `tag:linkly-dev-router`, 90-day expiry. Stored by hand in Secrets Manager as `linkly/dev/tailscale-auth-key` (plaintext, the key only).

Prod uses the same settings, tagged `tag:linkly-prod-router`, stored as `linkly/prod/tailscale-auth-key`.

**Rotating the key.** The current key expires around 16 March 2027. Before then, generate a new key with the same settings, then in Secrets Manager open the secret, choose Retrieve secret value, Edit, and paste the new key. A router that is already running is not affected, because the key is only used to join. The next rebuild uses the new key.

**DNS.** Both EKS APIs are private only (dev TEAMDELTA-94, prod TEAMDELTA-90), so the cluster hostname resolves to its private IPs from anywhere, and all kubectl and Helm traffic to the cluster goes through the router. You need to be connected to the tailnet to reach the API. On Linux, run `sudo tailscale set --accept-routes` once (macOS and Windows accept routes by default, and the GitHub Action passes `--accept-routes`). On the first apply, `terraform_data.wait_for_tailscale` in each environment's `helm.tf` waits (up to about 10 minutes) until the API can be reached through the router before any Helm release is installed. We don't add split DNS for `eu-west-2.eks.amazonaws.com`, because that domain covers both clusters' endpoints, and every lookup would fail whenever one of them is torn down.