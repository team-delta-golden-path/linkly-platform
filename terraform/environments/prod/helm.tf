# The API is private (TEAMDELTA-94). Waits until the EKS API can be reached through Tailscale before Helm installs anything.
resource "terraform_data" "wait_for_tailscale" {
  provisioner "local-exec" {
    command = "curl -sSk -o /dev/null --connect-timeout 5 --retry 40 --retry-delay 10 --retry-all-errors ${module.eks.cluster_endpoint}/livez"
  }

  depends_on = [module.tailscale_subnet_router]
}

resource "helm_release" "node_pool" {
  name             = "node-pool"
  chart            = "${path.module}/charts/node-pool"
  namespace        = "node-pools"
  create_namespace = true

  values = [templatefile("${path.module}/values/node-pool.yaml", {
    node_role_name    = module.iam.node_role_name
    subnet_ids        = module.vpc.private_subnet_ids
    security_group_id = module.vpc.eks_nodes_security_group_id
  })]

  depends_on = [module.eks, module.vpc, terraform_data.wait_for_tailscale]
}

# Gateway API v1.7.0 standard CRDs (Traefik Proxy v3.8 needs v1.7.0), kept in the repo as a small local chart
resource "helm_release" "gateway_api_crds" {
  name             = "gateway-api-crds"
  chart            = "${path.module}/charts/gateway-api-crds"
  namespace        = "traefik"
  create_namespace = true

  depends_on = [terraform_data.wait_for_tailscale]
}

resource "helm_release" "cert_manager" {
  name             = "cert-manager"
  repository       = "oci://quay.io/jetstack/charts"
  chart            = "cert-manager"
  version          = "v1.21.3"
  namespace        = "cert-manager"
  create_namespace = true

  values = [file("${path.module}/values/cert-manager.yaml")]

  depends_on = [helm_release.node_pool]
}

resource "helm_release" "traefik" {
  name             = "traefik"
  repository       = "https://traefik.github.io/charts"
  chart            = "traefik"
  version          = "43.2.0"
  namespace        = "traefik"
  create_namespace = true

  values = [templatefile("${path.module}/values/traefik.yaml", {
    nlb_dns_name               = module.nlb.dns_name
    websecure_target_group_arn = module.nlb.target_group_arns["websecure"]
    web_target_group_arn       = module.nlb.target_group_arns["web"]
    domain_name                = var.domain_name
    environment                = var.environment
  })]

  depends_on = [helm_release.gateway_api_crds, helm_release.cert_manager, helm_release.monitoring]
}

resource "helm_release" "external_dns" {
  name             = "external-dns"
  repository       = "https://kubernetes-sigs.github.io/external-dns/"
  chart            = "external-dns"
  version          = "1.24.0"
  namespace        = "external-dns"
  create_namespace = true

  values = [templatefile("${path.module}/values/external-dns.yaml", {
    environment  = var.environment
    domain_name  = var.domain_name
    cluster_name = var.cluster_name
  })]

  # ExternalDNS fails to start if the Gateway API CRDs aren't there yet
  depends_on = [helm_release.gateway_api_crds, helm_release.node_pool]
}

resource "helm_release" "external_secrets" {
  name             = "external-secrets"
  repository       = "https://charts.external-secrets.io"
  chart            = "external-secrets"
  version          = "2.15.0"
  namespace        = "external-secrets"
  create_namespace = true

  values = [file("${path.module}/values/external-secrets.yaml")]

  depends_on = [helm_release.node_pool]
}

# Install 2 for External Secrets: the store. It must come after ESO, because Helm
# cannot create a ClusterSecretStore in the same install as the CRDs that define it.
resource "helm_release" "secret_store" {
  name      = "secret-store"
  chart     = "${path.module}/charts/secret-store"
  namespace = "external-secrets"

  values = [file("${path.module}/values/secret-store.yaml")]

  depends_on = [helm_release.external_secrets]
}

resource "helm_release" "fluent_bit" {
  name             = "fluent-bit"
  repository       = "https://fluent.github.io/helm-charts"
  chart            = "fluent-bit"
  version          = "0.59.0"
  namespace        = "fluent-bit"
  create_namespace = true

  values = [templatefile("${path.module}/values/fluent-bit.yaml", {
    environment = var.environment
  })]

  depends_on = [helm_release.node_pool]
}

resource "helm_release" "kyverno" {
  name             = "kyverno"
  repository       = "https://kyverno.github.io/kyverno/"
  chart            = "kyverno"
  version          = "3.10.0"
  namespace        = "kyverno"
  create_namespace = true

  values = [file("${path.module}/values/kyverno.yaml")]

  depends_on = [helm_release.node_pool]
}

# Kyverno policies (TEAMDELTA-74). Separate install, because the policy types only exist once Kyverno is installed.
resource "helm_release" "kyverno_policies" {
  name      = "kyverno-policies"
  chart     = "${path.module}/charts/kyverno-policies"
  namespace = "kyverno"

  values = [file("${path.module}/values/kyverno-policies.yaml")]

  depends_on = [helm_release.kyverno]
}

resource "helm_release" "monitoring" {
  name             = "kube-prometheus-stack"
  repository       = "https://prometheus-community.github.io/helm-charts"
  chart            = "kube-prometheus-stack"
  version          = "96.2.2"
  namespace        = "monitoring"
  create_namespace = true
  timeout          = 600 # Auto Mode may need to add a node first

  values = [file("${path.module}/values/kube-prometheus-stack.yaml")]

  depends_on = [helm_release.node_pool, helm_release.secret_store, helm_release.gateway_api_crds]
}

# ---------------------------------------------------------------------------
# Argo CD (TEAMDELTA-51)
# ---------------------------------------------------------------------------

# Install 1: Argo CD. Repo access comes from an ExternalSecret in its values,
# so the store must exist first (ADR-0009).
resource "helm_release" "argocd" {
  name             = "argocd"
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = "10.20.9"
  namespace        = "argocd"
  create_namespace = true

  values = [templatefile("${path.module}/values/argocd.yaml", {
    domain_name = var.domain_name
    environment = var.environment
  })]

  depends_on = [helm_release.node_pool, helm_release.gateway_api_crds, helm_release.secret_store]
}

resource "helm_release" "argo_rollouts" {
  name             = "argo-rollouts"
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-rollouts"
  version          = "2.44.2"
  namespace        = "argo-rollouts"
  create_namespace = true

# Install 2: the services fence. It must come after Argo CD, because Helm
# cannot create an AppProject in the same install as the CRDs that define it.
  depends_on = [helm_release.node_pool]
}

resource "helm_release" "argocd_apps" {
  name       = "argocd-apps"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argocd-apps"
  version    = "2.0.10"
  namespace  = "argocd"

  values = [file("${path.module}/values/argocd-apps.yaml")]

  depends_on = [helm_release.argocd, helm_release.argo_rollouts]
}

