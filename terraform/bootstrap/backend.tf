terraform {
  backend "s3" {
    bucket       = "linkly-prod-tfstate"
    key          = "bootstrap/terraform.tfstate"
    region       = "eu-west-2"
    encrypt      = true
    use_lockfile = true
  }
}
