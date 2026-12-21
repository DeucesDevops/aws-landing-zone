# One VPC that every account uses to reach the internet, so only one place
# needs NAT (and, optionally, a firewall).

data "aws_availability_zones" "available" {
  provider = aws.network
  state    = "available"
}

locals {
  egress_cidr = "100.64.0.0/22" # outside 10.0.0.0/8 so it never clashes with a spoke
  azs         = slice(data.aws_availability_zones.available.names, 0, 2)
}

resource "aws_vpc" "egress" {
  provider             = aws.network
  cidr_block           = local.egress_cidr
  enable_dns_hostnames = true
  tags                 = { Name = "egress" }
}

resource "aws_internet_gateway" "egress" {
  provider = aws.network
  vpc_id   = aws_vpc.egress.id
  tags     = { Name = "egress" }
}

resource "aws_subnet" "public" {
  provider          = aws.network
  count             = 2
  vpc_id            = aws_vpc.egress.id
  cidr_block        = cidrsubnet(local.egress_cidr, 2, count.index)
  availability_zone = local.azs[count.index]
  tags              = { Name = "egress-public-${local.azs[count.index]}" }
}

resource "aws_subnet" "tgw" {
  provider          = aws.network
  count             = 2
  vpc_id            = aws_vpc.egress.id
  cidr_block        = cidrsubnet(local.egress_cidr, 2, count.index + 2)
  availability_zone = local.azs[count.index]
  tags              = { Name = "egress-tgw-${local.azs[count.index]}" }
}

resource "aws_eip" "nat" {
  provider = aws.network
  domain   = "vpc"
  tags     = { Name = "egress-nat" }
}

# One NAT gateway while learning. Production would have one per AZ.
resource "aws_nat_gateway" "egress" {
  provider      = aws.network
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public[0].id
  tags          = { Name = "egress" }
  depends_on    = [aws_internet_gateway.egress]
}

resource "aws_ec2_transit_gateway_vpc_attachment" "egress" {
  provider                                        = aws.network
  transit_gateway_id                              = aws_ec2_transit_gateway.hub.id
  vpc_id                                          = aws_vpc.egress.id
  subnet_ids                                      = aws_subnet.tgw[*].id
  transit_gateway_default_route_table_association = false
  transit_gateway_default_route_table_propagation = false
  tags                                            = { Name = "egress" }
}

resource "aws_ec2_transit_gateway_route_table_association" "egress" {
  provider                       = aws.network
  transit_gateway_attachment_id  = aws_ec2_transit_gateway_vpc_attachment.egress.id
  transit_gateway_route_table_id = aws_ec2_transit_gateway_route_table.egress.id
}

# Spokes send everything to the egress VPC.
resource "aws_ec2_transit_gateway_route" "spokes_default" {
  provider                       = aws.network
  destination_cidr_block         = "0.0.0.0/0"
  transit_gateway_attachment_id  = aws_ec2_transit_gateway_vpc_attachment.egress.id
  transit_gateway_route_table_id = aws_ec2_transit_gateway_route_table.spokes.id
}

# Inside the egress VPC: TGW subnets go out through NAT; public subnets send
# replies for spoke CIDRs back to the Transit Gateway.
resource "aws_route_table" "tgw" {
  provider = aws.network
  vpc_id   = aws_vpc.egress.id
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.egress.id
  }
  tags = { Name = "egress-tgw" }
}

resource "aws_route_table" "public" {
  provider = aws.network
  vpc_id   = aws_vpc.egress.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.egress.id
  }
  route {
    cidr_block         = var.spoke_cidr
    transit_gateway_id = aws_ec2_transit_gateway.hub.id
  }
  tags       = { Name = "egress-public" }
  depends_on = [aws_ec2_transit_gateway_vpc_attachment.egress]
}

resource "aws_route_table_association" "tgw" {
  provider       = aws.network
  count          = 2
  subnet_id      = aws_subnet.tgw[count.index].id
  route_table_id = aws_route_table.tgw.id
}

resource "aws_route_table_association" "public" {
  provider       = aws.network
  count          = 2
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

output "egress_vpc_id" {
  value = aws_vpc.egress.id
}
