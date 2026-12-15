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
            name = "wildcard-tls"
          }]
          namespacePolicy = {
            from = "All"
          }
        }
      }
    }

    extraObjects = [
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
          namespace = "traefik"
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