# The account settings Security Hub flags most often, applied everywhere.

module "baseline_management" {
  source = "../modules/account-baseline"
}

module "baseline_security" {
  source    = "../modules/account-baseline"
  providers = { aws = aws.security }
}

module "baseline_shared" {
  source    = "../modules/account-baseline"
  providers = { aws = aws.shared }
}

module "baseline_network" {
  source    = "../modules/account-baseline"
  providers = { aws = aws.network }
}

module "baseline_dev" {
  source    = "../modules/account-baseline"
  providers = { aws = aws.dev }
}

module "baseline_prod" {
  source    = "../modules/account-baseline"
  providers = { aws = aws.prod }
}
