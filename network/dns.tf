# One internal domain. Spoke VPCs in other accounts are added to this zone with an
# authorisation here and an association in their account (see the README).
resource "aws_route53_zone" "internal" {
  provider = aws.network
  name     = var.domain
  comment  = "Shared internal DNS"

  vpc {
    vpc_id = aws_vpc.egress.id
  }

  lifecycle {
    ignore_changes = [vpc] # other VPCs are associated from their own accounts
  }
}

output "internal_zone_id" {
  value = aws_route53_zone.internal.zone_id
}
