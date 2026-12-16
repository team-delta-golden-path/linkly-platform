## Tailscale setup (outside Terraform)

These live in the Tailscale admin console, not in this repo.

**Access controls.** Only tailnet members (the platform team) and pipeline runners (`tag:ci`) can reach the VPC, and only on 443 (EKS API) and 53 (DNS). The router's route is approved automatically, so a rebuild needs no clicks.

```hujson
{
  "tagOwners": {
    "tag:linkly-dev-router": ["autogroup:admin"],
    "tag:ci":                ["autogroup:admin"],
  },
  "autoApprovers": {
    "routes": { "10.1.0.0/16": ["tag:linkly-dev-router"] },
  },
  "grants": [
    {
      "src": ["autogroup:member", "tag:ci"],
      "dst": ["10.1.0.0/16"],
      "ip":  ["tcp:443", "udp:53", "tcp:53"],
    },
  ],
}
```

**Auth key.** Reusable, ephemeral, pre-approved, tagged `tag:linkly-dev-router`, 90-day expiry. Stored by hand in Secrets Manager as `linkly/dev/tailscale-auth-key` (plaintext, the key only).

**Rotating the key.** The current key expires around 16 March 2027. Before then, generate a new key with the same settings, then in Secrets Manager open the secret, choose Retrieve secret value, Edit, and paste the new key. A router that is already running is not affected, because the key is only used to join. The next rebuild uses the new key.

**DNS.** While the public endpoint is on, laptops resolve the cluster hostname to its public IPs, so kubectl goes over the internet, not the router. Once the public endpoint is closed (#94), the hostname resolves to the private IPs and all traffic goes through the router. We don't add split DNS for `eu-west-2.eks.amazonaws.com`, because that domain also covers prod's cluster endpoint, and every lookup would fail whenever dev is torn down.