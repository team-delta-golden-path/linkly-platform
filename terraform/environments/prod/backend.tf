terraform {
  backend "s3" {
    bucket       = "linkly-idp-prod"
    key          = "terraform.tfstate"
    region       = "eu-west-2"
    encrypt      = true
    use_lockfile = true
  }
}