resource "helm_release" "traefik" {
  name       = "traefik"
  repository = "https://traefik.github.io/charts"
  chart      = "traefik"
  version    = "43.2.0"

  create_namespace = true
  namespace        = "traefik"

  values = [yamlencode({
    service = {
      type = "ClusterIP"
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
    ]
  })]
}