output "account_ids" {
  description = "Read by the security and workloads stacks."
  value       = { for k, m in module.account : k => m.id }
}

output "organization_id" {
  value = aws_organizations_organization.this.id
}

output "management_account_id" {
  value = aws_organizations_organization.this.master_account_id
}
