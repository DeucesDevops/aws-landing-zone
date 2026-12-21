# IAM Identity Center must be enabled once in the console first
# (IAM Identity Center > Enable, in eu-west-2). Everything else is here.

data "aws_ssoadmin_instances" "this" {}

locals {
  sso_instance_arn  = tolist(data.aws_ssoadmin_instances.this.arns)[0]
  identity_store_id = tolist(data.aws_ssoadmin_instances.this.identity_store_ids)[0]

  permission_sets = {
    Admin     = { policy = "arn:aws:iam::aws:policy/AdministratorAccess", session = "PT4H" }
    Developer = { policy = "arn:aws:iam::aws:policy/PowerUserAccess", session = "PT8H" }
    ReadOnly  = { policy = "arn:aws:iam::aws:policy/ReadOnlyAccess", session = "PT8H" }
  }

  # Which group gets which permission set in which account.
  assignments = {
    "admins-Admin-security"  = { group = "platform-admins", set = "Admin", account = "security" }
    "admins-Admin-shared"    = { group = "platform-admins", set = "Admin", account = "shared" }
    "admins-Admin-network"   = { group = "platform-admins", set = "Admin", account = "network" }
    "admins-Admin-dev"       = { group = "platform-admins", set = "Admin", account = "dev" }
    "admins-Admin-prod"      = { group = "platform-admins", set = "Admin", account = "prod" }
    "devs-Developer-dev"     = { group = "developers", set = "Developer", account = "dev" }
    "devs-ReadOnly-prod"     = { group = "developers", set = "ReadOnly", account = "prod" }
    "devs-ReadOnly-security" = { group = "developers", set = "ReadOnly", account = "security" }
  }
}

resource "aws_ssoadmin_permission_set" "this" {
  for_each         = local.permission_sets
  name             = each.key
  instance_arn     = local.sso_instance_arn
  session_duration = each.value.session
}

resource "aws_ssoadmin_managed_policy_attachment" "this" {
  for_each           = local.permission_sets
  instance_arn       = local.sso_instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.this[each.key].arn
  managed_policy_arn = each.value.policy
}

resource "aws_identitystore_group" "this" {
  for_each          = toset(["platform-admins", "developers"])
  identity_store_id = local.identity_store_id
  display_name      = each.key
}

resource "aws_identitystore_user" "me" {
  identity_store_id = local.identity_store_id
  user_name         = var.sso_user.user_name
  display_name      = "${var.sso_user.given_name} ${var.sso_user.family_name}"

  name {
    given_name  = var.sso_user.given_name
    family_name = var.sso_user.family_name
  }

  emails {
    value   = var.sso_user.email
    primary = true
  }
}

resource "aws_identitystore_group_membership" "me" {
  for_each          = aws_identitystore_group.this
  identity_store_id = local.identity_store_id
  group_id          = each.value.group_id
  member_id         = aws_identitystore_user.me.user_id
}

resource "aws_ssoadmin_account_assignment" "this" {
  for_each           = local.assignments
  instance_arn       = local.sso_instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.this[each.value.set].arn
  principal_id       = aws_identitystore_group.this[each.value.group].group_id
  principal_type     = "GROUP"
  target_id          = module.account[each.value.account].id
  target_type        = "AWS_ACCOUNT"

  depends_on = [aws_ssoadmin_managed_policy_attachment.this]
}
