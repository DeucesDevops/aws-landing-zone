locals {
  accounts = {
    security = { name = "security", email = var.account_emails.security, ou = aws_organizations_organizational_unit.security.id }
    shared   = { name = "shared", email = var.account_emails.shared, ou = aws_organizations_organizational_unit.infrastructure.id }
    network  = { name = "network", email = var.account_emails.network, ou = aws_organizations_organizational_unit.infrastructure.id }
    dev      = { name = "dev", email = var.account_emails.dev, ou = aws_organizations_organizational_unit.nonprod.id }
    prod     = { name = "prod", email = var.account_emails.prod, ou = aws_organizations_organizational_unit.prod.id }
  }
}

module "account" {
  source   = "../modules/account"
  for_each = local.accounts

  name      = each.value.name
  email     = each.value.email
  parent_id = each.value.ou
}
