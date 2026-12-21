terraform {
  backend "s3" {
    bucket       = "tfstate-<ACCOUNT_ID>-eu-west-2" # from bootstrap output
    key          = "compliance/terraform.tfstate"
    region       = "eu-west-2"
    encrypt      = true
    use_lockfile = true
  }
}
