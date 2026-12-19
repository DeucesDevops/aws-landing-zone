locals {
  all_member_ous = {
    security       = aws_organizations_organizational_unit.security.id
    infrastructure = aws_organizations_organizational_unit.infrastructure.id
    workloads      = aws_organizations_organizational_unit.workloads.id
  }
}

module "scp_deny_leave_org" {
  source      = "../modules/scp"
  name        = "deny-leave-organization"
  description = "Member accounts cannot leave the organisation."
  content     = file("${path.module}/../policies/deny-leave-org.json")
  target_ids  = local.all_member_ous
}

module "scp_protect_logging" {
  source      = "../modules/scp"
  name        = "protect-security-logging"
  description = "Nobody in a member account can stop CloudTrail or GuardDuty."
  content     = file("${path.module}/../policies/deny-cloudtrail-changes.json")
  target_ids  = local.all_member_ous
}

module "scp_deny_root" {
  source      = "../modules/scp"
  name        = "deny-root-user"
  description = "The root user of member accounts can do nothing."
  content     = file("${path.module}/../policies/deny-root-user.json")
  target_ids  = local.all_member_ous
}

module "scp_regions" {
  source      = "../modules/scp"
  name        = "region-restriction"
  description = "Only the allowed regions can be used, except for global services."
  content     = templatefile("${path.module}/../policies/region-restriction.json.tftpl", { regions = var.allowed_regions })
  target_ids  = local.all_member_ous
}
