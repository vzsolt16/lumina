data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  availability_zones      = slice(data.aws_availability_zones.available.names, 0, var.availability_zone_count)
  nat_gateway_count       = var.nat_gateway_mode == "single" ? 1 : var.availability_zone_count
  public_route_table_name = "${var.name_prefix}-public"
}

resource "aws_vpc" "this" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(var.common_tags, {
    Name = "${var.name_prefix}-vpc"
  })
}

resource "aws_subnet" "public" {
  count = var.availability_zone_count

  vpc_id                  = aws_vpc.this.id
  cidr_block              = var.public_subnet_cidrs[count.index]
  availability_zone       = local.availability_zones[count.index]
  map_public_ip_on_launch = true

  tags = merge(var.common_tags, {
    Name                     = "${var.name_prefix}-public-${local.availability_zones[count.index]}"
    "kubernetes.io/role/elb" = "1"
  })
}

resource "aws_subnet" "private" {
  count = var.availability_zone_count

  vpc_id                  = aws_vpc.this.id
  cidr_block              = var.private_subnet_cidrs[count.index]
  availability_zone       = local.availability_zones[count.index]
  map_public_ip_on_launch = false

  tags = merge(var.common_tags, {
    Name                              = "${var.name_prefix}-private-${local.availability_zones[count.index]}"
    "kubernetes.io/role/internal-elb" = "1"
  })
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = merge(var.common_tags, {
    Name = "${var.name_prefix}-igw"
  })
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id

  tags = merge(var.common_tags, {
    Name = local.public_route_table_name
  })
}

resource "aws_route" "public_internet" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.this.id
}

resource "aws_route_table_association" "public" {
  count = var.availability_zone_count

  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

resource "aws_eip" "nat" {
  count = local.nat_gateway_count

  domain = "vpc"

  tags = merge(var.common_tags, {
    Name = "${var.name_prefix}-nat-eip-${count.index + 1}"
  })
}

resource "aws_nat_gateway" "this" {
  count = local.nat_gateway_count

  allocation_id = aws_eip.nat[count.index].id
  subnet_id     = aws_subnet.public[count.index].id

  tags = merge(var.common_tags, {
    Name = "${var.name_prefix}-nat-${count.index + 1}"
  })

  depends_on = [aws_internet_gateway.this]
}

resource "aws_route_table" "private" {
  count = local.nat_gateway_count

  vpc_id = aws_vpc.this.id

  tags = merge(var.common_tags, {
    Name = "${var.name_prefix}-private-${count.index + 1}"
  })
}

resource "aws_route" "private_nat" {
  count = local.nat_gateway_count

  route_table_id         = aws_route_table.private[count.index].id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.this[count.index].id
}

resource "aws_route_table_association" "private" {
  count = var.availability_zone_count

  subnet_id = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private[
    var.nat_gateway_mode == "single" ? 0 : count.index
  ].id
}

resource "aws_security_group" "eks_auth_endpoint" {
  count = var.enable_eks_auth_endpoint ? 1 : 0

  name_prefix = "${var.name_prefix}-eks-auth-"
  description = "HTTPS from private EKS worker subnets to the EKS Auth API endpoint."
  vpc_id      = aws_vpc.this.id
  egress      = []

  ingress {
    description = "EKS Pod Identity agent HTTPS from private worker subnets"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = slice(var.private_subnet_cidrs, 0, var.availability_zone_count)
  }

  tags = merge(var.common_tags, {
    Name = "${var.name_prefix}-eks-auth-endpoint"
  })
}

resource "aws_vpc_endpoint" "eks_auth" {
  count = var.enable_eks_auth_endpoint ? 1 : 0

  vpc_id              = aws_vpc.this.id
  service_name        = "com.amazonaws.${var.aws_region}.eks-auth"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.private[*].id
  security_group_ids  = [aws_security_group.eks_auth_endpoint[0].id]
  private_dns_enabled = var.eks_auth_endpoint_private_dns_enabled

  tags = merge(var.common_tags, {
    Name = "${var.name_prefix}-eks-auth"
  })
}
