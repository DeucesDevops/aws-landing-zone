variable "name" { type = string }
variable "email" { type = string }
variable "parent_id" { type = string }

resource "aws_organizations_account" "this" {
  name      = var.name
  email     = var.email
  parent_id = var.parent_id

  # The admin role that the management account uses to reach this account.
  role_name = "OrganizationAccountAccessRole"

  # Closing an account is slow and hard to undo: removing it from code
  # only takes it out of Terraform.
  close_on_deletion = false

  lifecycle {
    ignore_changes = [role_name] # AWS never returns it after creation
  }
}

output "id" { value = aws_organizations_account.this.id }
output "arn" { value = aws_organizations_account.this.arn }
