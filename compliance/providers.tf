variable "region" {
  type    = string
  default = "eu-west-2"
}

variable "state_bucket" { type = string }

data "terraform_remote_state" "org" {
  backend = "s3"
  config = {
    bucket = var.state_bucket
    key    = "organization/terraform.tfstate"
    region = var.region
  }
}

locals {
  ids     = data.terraform_remote_state.org.outputs.account_ids
  org_id  = data.terraform_remote_state.org.outputs.organization_id
  mgmt_id = data.terraform_remote_state.org.outputs.management_account_id
}

provider "aws" {
  region = var.region
  default_tags {
    tags = { Project = "aws-landing-zone", Stack = "compliance", ManagedBy = "terraform" }
  }
}

# One provider per member account, for the account baseline.
provider "aws" {
  alias  = "security"
  region = var.region
  assume_role {
    role_arn = "arn:aws:iam::${local.ids["security"]}:role/OrganizationAccountAccessRole"
  }
}

provider "aws" {
  alias  = "shared"
  region = var.region
  assume_role {
    role_arn = "arn:aws:iam::${local.ids["shared"]}:role/OrganizationAccountAccessRole"
  }
}

provider "aws" {
  alias  = "network"
  region = var.region
  assume_role {
    role_arn = "arn:aws:iam::${local.ids["network"]}:role/OrganizationAccountAccessRole"
  }
}

provider "aws" {
  alias  = "dev"
  region = var.region
  assume_role {
    role_arn = "arn:aws:iam::${local.ids["dev"]}:role/OrganizationAccountAccessRole"
  }
}

provider "aws" {
  alias  = "prod"
  region = var.region
  assume_role {
    role_arn = "arn:aws:iam::${local.ids["prod"]}:role/OrganizationAccountAccessRole"
  }
}
