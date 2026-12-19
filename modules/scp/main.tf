variable "name" { type = string }
variable "description" { type = string }
variable "content" { type = string }
variable "target_ids" {
  description = "OUs or accounts to attach the policy to, keyed by a fixed name (the IDs aren't known until apply)."
  type        = map(string)
}

resource "aws_organizations_policy" "this" {
  name        = var.name
  description = var.description
  type        = "SERVICE_CONTROL_POLICY"
  content     = var.content
}

resource "aws_organizations_policy_attachment" "this" {
  for_each  = var.target_ids
  policy_id = aws_organizations_policy.this.id
  target_id = each.value
}

output "id" { value = aws_organizations_policy.this.id }
