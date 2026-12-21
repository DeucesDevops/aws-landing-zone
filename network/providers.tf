variable "region" {
  type    = string
  default = "eu-west-2"
}

variable "state_bucket" { type = string }

variable "domain" {
  description = "Internal DNS domain shared by every VPC, e.g. internal.example.com"
  type        = string
  default     = "internal.devops.lab"
}

variable "spoke_cidr" {
  description = "Covers every spoke VPC, so return traffic finds its way back through the Transit Gateway."
  type        = string
  default     = "10.0.0.0/8"
}

variable "spoke_attachments" {
  description = <<-EOT
    Transit Gateway attachments made by spoke VPCs in other accounts, by name => attachment ID.
    Add one after a spoke attaches (for example the link shortener's dev VPC), then apply again
    so this stack associates it with the spokes route table.
  EOT
  type        = map(string)
  default     = {}
}

data "terraform_remote_state" "org" {
  backend = "s3"
  config = {
    bucket = var.state_bucket
    key    = "organization/terraform.tfstate"
    region = var.region
  }
}

locals {
  ids    = data.terraform_remote_state.org.outputs.account_ids
  org_id = data.terraform_remote_state.org.outputs.organization_id
}

# The management account: turns on RAM sharing inside the organisation.
provider "aws" {
  region = var.region
}

provider "aws" {
  alias  = "network"
  region = var.region
  assume_role {
    role_arn = "arn:aws:iam::${local.ids["network"]}:role/OrganizationAccountAccessRole"
  }
  default_tags {
    tags = { Project = "aws-landing-zone", Stack = "network", ManagedBy = "terraform" }
  }
}

provider "aws" {
  alias  = "security"
  region = var.region
  assume_role {
    role_arn = "arn:aws:iam::${local.ids["security"]}:role/OrganizationAccountAccessRole"
  }
}
