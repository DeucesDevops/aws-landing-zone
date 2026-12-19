# Per-account GitHub roles and the shared ECR registry.
#   shared account: ECR repos + CI roles that push images
#   dev / prod:     deploy roles that run Terraform and deploys
# Add a repo here when a new project needs AWS, then apply.

variable "region" {
  type    = string
  default = "eu-west-2"
}

variable "state_bucket" { type = string }
variable "github_owner" { type = string }

variable "ecr_repositories" {
  type = list(string)
  default = [
    "link-shortener",
    "food-delivery/gateway",
    "food-delivery/orders",
    "food-delivery/restaurants",
    "food-delivery/riders",
    "food-delivery/payments",
    "backstage",
  ]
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
  ids = data.terraform_remote_state.org.outputs.account_ids

  admin      = "arn:aws:iam::aws:policy/AdministratorAccess"
  ecr_pusher = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryPowerUser"
  ci_subject = ["ref:refs/heads/main", "pull_request"]
}

provider "aws" {
  alias  = "shared"
  region = var.region
  assume_role {
    role_arn = "arn:aws:iam::${local.ids["shared"]}:role/OrganizationAccountAccessRole"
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

# ---------- shared account: images
resource "aws_ecr_repository" "this" {
  provider             = aws.shared
  for_each             = toset(var.ecr_repositories)
  name                 = each.key
  image_tag_mutability = "IMMUTABLE" # a tag always means the same image

  image_scanning_configuration {
    scan_on_push = true
  }
}

resource "aws_ecr_lifecycle_policy" "this" {
  provider   = aws.shared
  for_each   = aws_ecr_repository.this
  repository = each.value.name
  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep the last 30 images"
      selection    = { tagStatus = "any", countType = "imageCountMoreThan", countNumber = 30 }
      action       = { type = "expire" }
    }]
  })
}

# Dev and prod can pull every image.
resource "aws_ecr_repository_policy" "this" {
  provider   = aws.shared
  for_each   = aws_ecr_repository.this
  repository = each.value.name
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid    = "PullFromWorkloadAccounts"
      Effect = "Allow"
      Principal = {
        AWS = ["arn:aws:iam::${local.ids["dev"]}:root", "arn:aws:iam::${local.ids["prod"]}:root"]
      }
      Action = ["ecr:BatchGetImage", "ecr:GetDownloadUrlForLayer", "ecr:BatchCheckLayerAvailability"]
    }]
  })
}

module "shared_ci" {
  source       = "../modules/github-oidc-role"
  providers    = { aws = aws.shared }
  github_owner = var.github_owner
  roles = {
    "link-shortener-ci"           = { repo = "link-shortener", subjects = local.ci_subject, policy_arns = [local.ecr_pusher] }
    "food-delivery-app-ci"        = { repo = "food-delivery-app", subjects = local.ci_subject, policy_arns = [local.ecr_pusher] }
    "developer-cloud-platform-ci" = { repo = "developer-cloud-platform", subjects = local.ci_subject, policy_arns = [local.ecr_pusher] }
    # Project 3: services created from the Backstage template get new repos, so this role
    # trusts the main branch of ANY repo you own, and may create ECR repositories.
    "golden-path-ci" = {
      repo        = "*"
      subjects    = ["ref:refs/heads/main"]
      policy_arns = ["arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryFullAccess"]
    }
  }
}

# ---------- dev: plans on PRs and applies on main
module "dev_deploy" {
  source       = "../modules/github-oidc-role"
  providers    = { aws = aws.dev }
  github_owner = var.github_owner
  roles = {
    "link-shortener-deploy"      = { repo = "link-shortener", subjects = concat(local.ci_subject, ["environment:dev"]), policy_arns = [local.admin] }
    "food-delivery-infra-deploy" = { repo = "food-delivery-infra", subjects = concat(local.ci_subject, ["environment:dev"]), policy_arns = [local.admin] }
  }
}

# ---------- prod: only jobs in the approved "prod" environment
module "prod_deploy" {
  source       = "../modules/github-oidc-role"
  providers    = { aws = aws.prod }
  github_owner = var.github_owner
  roles = {
    "link-shortener-deploy"      = { repo = "link-shortener", subjects = ["environment:prod"], policy_arns = [local.admin] }
    "food-delivery-infra-deploy" = { repo = "food-delivery-infra", subjects = ["environment:prod"], policy_arns = [local.admin] }
  }
}

# ---------- a state bucket in each workload account, for app stacks
module "dev_state" {
  source    = "../modules/state-bucket"
  providers = { aws = aws.dev }
  name      = "tfstate-${local.ids["dev"]}-${var.region}"
}

module "prod_state" {
  source    = "../modules/state-bucket"
  providers = { aws = aws.prod }
  name      = "tfstate-${local.ids["prod"]}-${var.region}"
}

output "state_buckets" {
  description = "Use these in the backend.tf of app repos."
  value       = { dev = module.dev_state.name, prod = module.prod_state.name }
}

output "ecr_registry" {
  value = "${local.ids["shared"]}.dkr.ecr.${var.region}.amazonaws.com"
}

output "role_arns" {
  value = {
    shared = module.shared_ci.role_arns
    dev    = module.dev_deploy.role_arns
    prod   = module.prod_deploy.role_arns
  }
}
