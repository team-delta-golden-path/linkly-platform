# Route 53 Zone

Creates the Route 53 hosted zone every Linkly service's address sits under, for example `<service>.delta.tm-ibrahimali.com`. The parent domain lives in a separate AWS account, so its NS records pointing at this zone are added by hand and logged in `docs/infra-changelog.md`. The zone is protected from destroy because it lives in bootstrap, which is never torn down, and recreating it would change its name servers and break delegation. Costs about $0.50 a month.

```hcl
module "route53_zone" {
  source             = "./modules/route53-zone"
  zone_name          = "delta.tm-ibrahimali.com"
  parent_domain_name = "tm-ibrahimali.com"

  tags = {
    Team       = "platform"
    Service    = "platform"
    CostCentre = "platform"
    Component  = "dns"
  }
}
```