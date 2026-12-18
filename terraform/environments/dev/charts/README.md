## gateway-api-crds (vendored, don't edit)

The Gateway API standard channel CRDs, copied unchanged from kubernetes-sigs/gateway-api and wrapped in a minimal chart so Helm manages them.

- Source: https://github.com/kubernetes-sigs/gateway-api, tag `v1.7.0`, folder `config/crd/standard`
- Why v1.7.0: Traefik Proxy v3.8 (Traefik chart 43.x) needs the Gateway API v1.7.0 CRDs. With v1.5.1, Traefik ignored every HTTPRoute.
- Includes the `safe-upgrades` ValidatingAdmissionPolicy, which blocks installing older Gateway API CRDs over these.

**Check the copy is untouched** (run from this environment's folder):

    git clone --depth 1 --branch v1.7.0 https://github.com/kubernetes-sigs/gateway-api /tmp/gateway-api
    diff -r /tmp/gateway-api/config/crd/standard charts/gateway-api-crds/templates

No output from `diff` means it matches.

**Upgrade:** check the Traefik chart's changelog for the Gateway API version it needs. Then replace the `templates` folder with `config/crd/standard` from that tag, and bump `version` and `appVersion` in `Chart.yaml`. Do dev first, then prod.

`node-pool` is our own chart (EKS Auto Mode NodePool and NodeClass), so edit it normally.