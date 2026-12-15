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


# ---------------------------------------------------------------------------
# Argo CD (TEAMDELTA-51)
# ---------------------------------------------------------------------------

# GitHub App credentials, created once by hand in Secrets Manager.
# JSON keys: app_id, installation_id, private_key.
data "aws_secretsmanager_secret_version" "argocd_github_app" {
  secret_id = "linkly/argocd-github-app"
}

locals {
  argocd_github_app = jsondecode(data.aws_secretsmanager_secret_version.argocd_github_app.secret_string)
}

# Install 1: Argo CD, plus the key it uses to read linkly-gitops.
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

    configs = {
      repositories = {
        linkly-gitops = {
          url                     = "https://github.com/team-delta-golden-path/linkly-gitops.git"
          type                    = "git"
          githubAppID             = tostring(local.argocd_github_app.app_id)
          githubAppInstallationID = tostring(local.argocd_github_app.installation_id)
          githubAppPrivateKey     = local.argocd_github_app.private_key
        }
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
        description = "Linkly services, dev and prod namespaces only"

        # Apps may only read from this repo.
        sourceRepos = ["https://github.com/team-delta-golden-path/linkly-gitops.git"]

        # Apps may only deploy to these namespaces, in this cluster.
        destinations = [
          { server = "https://kubernetes.default.svc", namespace = "*-dev" },
          { server = "https://kubernetes.default.svc", namespace = "*-prod" },
        ]

        # The only cluster-wide thing apps may create: their own namespace.
        clusterResourceWhitelist = [
          { group = "", kind = "Namespace", name = "*-dev" },
          { group = "", kind = "Namespace", name = "*-prod" },
        ]
      }
    }
  })]

  depends_on = [helm_release.argocd]
}
