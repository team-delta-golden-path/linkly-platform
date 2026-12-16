# Charts

## gateway-crds-helm (vendored, don't edit)

A copy of Envoy's `gateway-crds-helm` chart, kept in the repo so plans and applies don't depend on Docker Hub, which was refusing the runners' anonymous pulls (429 and 401).

- Source: `oci://docker.io/envoyproxy/gateway-crds-helm`
- Version: `v1.8.3` (installs the kubernetes-sigs/gateway-api v1.5.1 CRDs)
- OCI digest: `sha256:99b14db0bc57c8f413023d66145a2c53e8ed47f85fe0163b675c04165ff242d4`
- SHA-256 of `gateway-crds-helm-v1.8.3.tgz`: `7c735022c4e702328262ba8fa6c8a39d0011ece4d41f70a5cdf3938d97be1f36`

Our values only turn on the standard Gateway API CRDs. The experimental channel and the Envoy Gateway CRDs in the chart are switched off.

Don't edit these files. They're excluded from pre-commit so they stay exactly as published.

**Check the copy is untouched** (run from this environment's folder, for example `terraform/environments/dev`):

    mkdir -p /tmp/check && cd /tmp/check
    helm pull oci://docker.io/envoyproxy/gateway-crds-helm --version v1.8.3
    shasum -a 256 gateway-crds-helm-v1.8.3.tgz   # should match the SHA-256 above
    tar -xzf gateway-crds-helm-v1.8.3.tgz
    cd - && diff -r /tmp/check/gateway-crds-helm charts/gateway-crds-helm

No output from `diff` means it matches.

**Upgrade:** check the new Gateway API version works with Traefik first. Then delete the folder, `helm pull` the new version with `--untar`, and update the version, digest and checksum above. Do dev first, then prod.

`node-pool` is our own chart (EKS Auto Mode NodePool and NodeClass), so edit it normally.