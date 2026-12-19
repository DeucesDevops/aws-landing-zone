# Runs in the management account (the one you bootstrapped).
provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project   = "aws-landing-zone"
      Stack     = "organization"
      ManagedBy = "terraform"
    }
  }
}
