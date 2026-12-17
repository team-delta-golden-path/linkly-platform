moved {
  from = module.demo_svc_identity
  to   = module.service_identity["demo-svc"]
}

moved {
  from = module.other_svc_identity
  to   = module.service_identity["other-svc"]
}
