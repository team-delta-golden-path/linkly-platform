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
      replicas = 1
    }
    podDisruptionBudget = {
      enabled = false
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
      annotations = {
        "external-dns.alpha.kubernetes.io/target" = module.nlb.dns_name
      }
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

resource "helm_release" "external_dns" {
  name             = "external-dns"
  repository       = "https://kubernetes-sigs.github.io/external-dns/"
  chart            = "external-dns"
  version          = "1.24.0"
  namespace        = "external-dns"
  create_namespace = true

  values = [yamlencode({
    provider = {
      name = "aws"
    }
    # Pod Identity gives credentials but no region
    env = [{
      name  = "AWS_DEFAULT_REGION"
      value = "eu-west-2"
    }]
    serviceAccount = {
      name = "external-dns" # must match the Pod Identity association
    }

    # Create a record for each HTTPRoute hostname
    sources = ["gateway-httproute"]

    # Dev and prod share one zone, so each cluster only manages its own subdomain and its own records
    domainFilters = ["${var.environment}.${var.domain_name}"]
    txtOwnerId    = var.cluster_name

    # Delete records when their HTTPRoute is deleted. Safe because of domainFilters and txtOwnerId.
    policy   = "sync"
    registry = "txt"
  })]

  # ExternalDNS fails to start if the Gateway API CRDs aren't there yet
  depends_on = [helm_release.gateway_api_crds]
}

resource "helm_release" "external_secrets" {
  name             = "external-secrets"
  repository       = "https://charts.external-secrets.io"
  chart            = "external-secrets"
  version          = "2.15.0"
  namespace        = "external-secrets"
  create_namespace = true

  values = [yamlencode({
    installCRDs = true
    serviceAccount = {
      name = "external-secrets" # must match the Pod Identity association
    }
  })]
}

resource "helm_release" "fluent_bit" {
  name             = "fluent-bit"
  repository       = "https://fluent.github.io/helm-charts"
  chart            = "fluent-bit"
  version          = "0.59.0"
  namespace        = "fluent-bit"
  create_namespace = true

  values = [yamlencode({
    serviceAccount = {
      name = "fluent-bit" # must match the Pod Identity association
    }
    # One log group per namespace, e.g. /linkly/dev/demo-svc-dev (ADR-0008, 30-day retention)
    config = {
      outputs = <<-EOT
        [OUTPUT]
            Name                cloudwatch_logs
            Match               kube.*
            region              eu-west-2
            log_group_name      /linkly/${var.environment}/unmatched
            log_group_template  /linkly/${var.environment}/$kubernetes['namespace_name']
            log_stream_template $kubernetes['pod_name'].$kubernetes['container_name']
            log_stream_prefix   fallback-
            auto_create_group   On
            log_retention_days  30
      EOT
    }
  })]
}

resource "helm_release" "kyverno" {
  name             = "kyverno"
  repository       = "https://kyverno.github.io/kyverno/"
  chart            = "kyverno"
  version          = "3.10.0"
  namespace        = "kyverno"
  create_namespace = true

  # Policies come with the cosign work (ADR-0011). 1 replica in dev, prod runs more.
  values = [yamlencode({
    admissionController = {
      replicas = 1
      rbac = {
        serviceAccount = {
          name = "kyverno-admission-controller" # must match the Pod Identity association
        }
      }
    }
  })]
}

resource "helm_release" "monitoring" {
  name             = "kube-prometheus-stack"
  repository       = "https://prometheus-community.github.io/helm-charts"
  chart            = "kube-prometheus-stack"
  version          = "96.2.2"
  namespace        = "monitoring"
  create_namespace = true
  timeout          = 600 # Auto Mode may need to add a node first

  values = [yamlencode({
    # Auto Mode runs the control plane and kube-proxy, so there is nothing to scrape
    kubeEtcd              = { enabled = false }
    kubeControllerManager = { enabled = false }
    kubeScheduler         = { enabled = false }
    kubeProxy             = { enabled = false }

    prometheus = {
      prometheusSpec = {
        replicas  = 1
        retention = "14d"
        # Scrape ServiceMonitors and PodMonitors from every chart, not just this one
        serviceMonitorSelectorNilUsesHelmValues = false
        podMonitorSelectorNilUsesHelmValues     = false
        resources = {
          requests = { cpu = "200m", memory = "1Gi" }
        }
        storageSpec = {
          volumeClaimTemplate = {
            spec = {
              storageClassName = "gp3"
              accessModes      = ["ReadWriteOnce"]
              resources        = { requests = { storage = "20Gi" } }
            }
          }
        }
      }
    }

    grafana = {
      "grafana.ini" = {
        "auth.anonymous" = { enabled = false }
        users            = { auto_assign_org_role = "Viewer" } # "Nobody should have admin"
      }
      # Picks up dashboards from every namespace, including the shared service chart's
      sidecar = {
        dashboards = { enabled = true, searchNamespace = "ALL" }
      }
    }

    # Auto Mode has no default StorageClass, so without this the Prometheus volume stays Pending
    extraManifests = [{
      apiVersion = "storage.k8s.io/v1"
      kind       = "StorageClass"
      metadata = {
        name        = "gp3"
        annotations = { "storageclass.kubernetes.io/is-default-class" = "true" }
      }
      provisioner       = "ebs.csi.eks.amazonaws.com"
      volumeBindingMode = "WaitForFirstConsumer"
      reclaimPolicy     = "Delete"
      parameters        = { type = "gp3", encrypted = "true" }
    }]
  })]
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