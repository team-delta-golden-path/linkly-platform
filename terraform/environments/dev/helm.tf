# Envoy's chart v1.8.3 installs the kubernetes-sigs/gateway-api v1.5.1 standard-install CRDs.
# Upgrade it on purpose: check that the new Gateway API version works with Traefik first.
resource "helm_release" "gateway_api_crds" {
  name             = "gateway-api-crds"
  repository       = "oci://docker.io/envoyproxy"
  chart            = "gateway-crds-helm"
  version          = "v1.8.3"
  namespace        = "traefik"
  create_namespace = true

  values = [yamlencode({
    crds = {
      gatewayAPI = {
        enabled = true
        channel = "standard"
      }
      envoyGateway = {
        enabled = false
      } # only the Gateway API CRDs, nothing from Envoy
    }
  })]
}

resource "helm_release" "cert_manager" {
  name             = "cert-manager"
  repository       = "oci://quay.io/jetstack/charts"
  chart            = "cert-manager"
  version          = "v1.21.3"
  namespace        = "cert-manager"
  create_namespace = true

  values = [yamlencode({
    crds = {
      enabled = true
      keep    = true # deleting the release doesn't delete every certificate
    }
    serviceAccount = {
      name = "cert-manager"
    }
    # The ACME account key is stored in certs, which the plan role can't read
    clusterResourceNamespace = "certs"
  })]
}

resource "helm_release" "traefik" {
  name       = "traefik"
  repository = "https://traefik.github.io/charts"
  chart      = "traefik"
  version    = "43.2.0"

  create_namespace = true
  namespace        = "traefik"

  values = [yamlencode({
    deployment = {
      replicas = 3
    }
    podDisruptionBudget = {
      enabled        = true
      maxUnavailable = 1
    }

    service = {
      type = "ClusterIP"
    }

    # HTTP redirects to HTTPS
    ports = {
      web = {
        redirections = {
          entryPoint = {
            to        = "websecure"
            scheme    = "https"
            permanent = true
          }
        }
      }
    }

    providers = {
      kubernetesGateway = {
        enabled = true
      }
    }

    gateway = {
      name = "traefik-gateway"
      listeners = {
        web = {
          namespacePolicy = {
            from = "All"
          }
        }
        websecure = {
          port     = 8443
          protocol = "HTTPS"
          mode     = "Terminate"
          certificateRefs = [{
            name      = "wildcard-tls"
            namespace = "certs" # allowed by the ReferenceGrant below
          }]
          namespacePolicy = {
            from = "All"
          }
        }
      }
    }

    extraObjects = [
      # Holds the wildcard Secret and the ACME account key. The plan role is never given this namespace.
      {
        apiVersion = "v1"
        kind       = "Namespace"
        metadata = {
          name = "certs"
        }
      },
      # Lets the Traefik Gateway use the wildcard Secret from certs
      {
        apiVersion = "gateway.networking.k8s.io/v1"
        kind       = "ReferenceGrant"
        metadata = {
          name      = "traefik-gateway-wildcard"
          namespace = "certs"
        }
        spec = {
          from = [{
            group     = "gateway.networking.k8s.io"
            kind      = "Gateway"
            namespace = "traefik"
          }]
          to = [{
            group = ""
            kind  = "Secret"
            name  = "wildcard-tls"
          }]
        }
      },
      {
        apiVersion = "eks.amazonaws.com/v1"
        kind       = "TargetGroupBinding"
        metadata = {
          name      = "traefik-websecure"
          namespace = "traefik"
        }
        spec = {
          serviceRef = {
            name = "traefik"
            port = 443
          }
          targetGroupARN = module.nlb.target_group_arns["websecure"]
          targetType     = "ip"
        }
      },
      {
        apiVersion = "eks.amazonaws.com/v1"
        kind       = "TargetGroupBinding"
        metadata = {
          name      = "traefik-web"
          namespace = "traefik"
        }
        spec = {
          serviceRef = {
            name = "traefik"
            port = 80
          }
          targetGroupARN = module.nlb.target_group_arns["web"]
          targetType     = "ip"
        }
      },
      # Let's Encrypt staging first (ticket), switch to production once Ready
      {
        apiVersion = "cert-manager.io/v1"
        kind       = "ClusterIssuer"
        metadata = {
          name = "letsencrypt-staging"
        }
        spec = {
          acme = {
            server = "https://acme-staging-v02.api.letsencrypt.org/directory"
            privateKeySecretRef = {
              name = "letsencrypt-staging-account"
            }
            solvers = [{
              selector = {
                dnsZones = [var.domain_name]
              }
              dns01 = {
                route53 = {
                  region       = "eu-west-2"
                  hostedZoneID = data.aws_route53_zone.platform.zone_id
                }
              }
            }]
          }
        }
      },
      {
        apiVersion = "cert-manager.io/v1"
        kind       = "Certificate"
        metadata = {
          name      = "wildcard"
          namespace = "certs"
        }
        spec = {
          secretName = "wildcard-tls"
          issuerRef = {
            kind = "ClusterIssuer"
            name = "letsencrypt-staging"
          }
          dnsNames = ["*.${var.environment}.${var.domain_name}"] # *.dev.delta.tm-ibrahimali.com
        }
      },
    ]
  })]

  depends_on = [helm_release.gateway_api_crds, helm_release.cert_manager]
}

# ---------------------------------------------------------------------------
# Argo CD (TEAMDELTA-51)
# ---------------------------------------------------------------------------

# Install 1: Argo CD. Repo access is added separately, through External Secrets (ADR-0009).
resource "helm_release" "argocd" {
  name       = "argocd"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argo-cd"
  version    = "10.20.9"

  create_namespace = true
  namespace        = "argocd"

  values = [yamlencode({
    # Dex is for single sign-on and notifications are for Slack or email. We use neither.
    dex           = { enabled = false }
    notifications = { enabled = false }

    # No public address: reach the UI by port-forward only.
    server = {
      service = {
        type = "ClusterIP"
      }
    }

  })]
}

# Install 2: the services fence. It must come after Argo CD, because Helm
# cannot create an AppProject in the same install as the CRDs that define it.
resource "helm_release" "argocd_apps" {
  name       = "argocd-apps"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argocd-apps"
  version    = "2.0.10"

  namespace = "argocd"

  values = [yamlencode({
    projects = {
      services = {
        namespace   = "argocd"
        description = "Linkly services, dev namespaces only"

        # Apps may only read from this repo.
        sourceRepos = ["https://github.com/team-delta-golden-path/linkly-gitops.git"]

        # Apps may only deploy to these namespaces, in this cluster.
        destinations = [
          { server = "https://kubernetes.default.svc", namespace = "*-dev" },
        ]

        # The only cluster-wide thing apps may create: their own namespace.
        clusterResourceWhitelist = [
          { group = "", kind = "Namespace", name = "*-dev" },
        ]
      }
    }
  })]

  depends_on = [helm_release.argocd]
}