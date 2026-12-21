locals {
  pod_identities = {
    cert-manager = {
      namespace       = "cert-manager"
      service_account = "cert-manager"
    }
    external-secrets = {
      namespace       = "external-secrets"
      service_account = "external-secrets"
    }
    fluent-bit = {
      namespace       = "fluent-bit"
      service_account = "fluent-bit"
    }
    kyverno = {
      namespace       = "kyverno"
      service_account = "kyverno-admission-controller"
    }
    kyverno-reports = {
      namespace       = "kyverno"
      service_account = "kyverno-reports-controller"
      role            = "kyverno"
    }
    external-dns = {
      namespace       = "external-dns"
      service_account = "external-dns"
    }
  }
}