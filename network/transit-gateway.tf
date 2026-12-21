# Hub and spoke. Two route tables keep spokes apart:
#   spokes: every spoke VPC; its only route is 0.0.0.0/0 to the egress VPC
#   egress: the egress VPC; it learns every spoke's CIDR by propagation
# So dev and prod can both reach the internet, but not each other.

# Lets RAM shares inside the organisation be accepted automatically.
resource "aws_ram_sharing_with_organization" "this" {}

resource "aws_ec2_transit_gateway" "hub" {
  provider                        = aws.network
  description                     = "Organisation hub"
  default_route_table_association = "disable"
  default_route_table_propagation = "disable"
  auto_accept_shared_attachments  = "enable" # spokes in other accounts attach without a manual accept
  dns_support                     = "enable"
  tags                            = { Name = "org-hub" }
}

resource "aws_ec2_transit_gateway_route_table" "spokes" {
  provider           = aws.network
  transit_gateway_id = aws_ec2_transit_gateway.hub.id
  tags               = { Name = "spokes" }
}

resource "aws_ec2_transit_gateway_route_table" "egress" {
  provider           = aws.network
  transit_gateway_id = aws_ec2_transit_gateway.hub.id
  tags               = { Name = "egress" }
}

resource "aws_ram_resource_share" "tgw" {
  provider                  = aws.network
  name                      = "org-transit-gateway"
  allow_external_principals = false
  depends_on                = [aws_ram_sharing_with_organization.this]
}

resource "aws_ram_resource_association" "tgw" {
  provider           = aws.network
  resource_arn       = aws_ec2_transit_gateway.hub.arn
  resource_share_arn = aws_ram_resource_share.tgw.arn
}

resource "aws_ram_principal_association" "org" {
  provider           = aws.network
  principal          = "arn:aws:organizations::${data.terraform_remote_state.org.outputs.management_account_id}:organization/${local.org_id}"
  resource_share_arn = aws_ram_resource_share.tgw.arn
}

# Spokes: associate with "spokes", propagate their CIDR into "egress".
resource "aws_ec2_transit_gateway_route_table_association" "spoke" {
  provider                       = aws.network
  for_each                       = var.spoke_attachments
  transit_gateway_attachment_id  = each.value
  transit_gateway_route_table_id = aws_ec2_transit_gateway_route_table.spokes.id
}

resource "aws_ec2_transit_gateway_route_table_propagation" "spoke" {
  provider                       = aws.network
  for_each                       = var.spoke_attachments
  transit_gateway_attachment_id  = each.value
  transit_gateway_route_table_id = aws_ec2_transit_gateway_route_table.egress.id
}

output "transit_gateway_id" {
  description = "Give this to spoke VPCs (link-shortener: transit_gateway_id)."
  value       = aws_ec2_transit_gateway.hub.id
}
