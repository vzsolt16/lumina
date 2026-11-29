output "vpc_id" {
  description = "ID of the VPC."
  value       = aws_vpc.this.id
}

output "vpc_cidr" {
  description = "IPv4 CIDR block of the VPC."
  value       = aws_vpc.this.cidr_block
}

output "public_subnet_ids" {
  description = "IDs of the public subnets, ordered by Availability Zone."
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "IDs of the private subnets, ordered by Availability Zone."
  value       = aws_subnet.private[*].id
}

output "availability_zone_names" {
  description = "Availability Zones selected for this VPC."
  value       = local.availability_zones
}

output "internet_gateway_id" {
  description = "ID of the VPC Internet Gateway."
  value       = aws_internet_gateway.this.id
}

output "nat_gateway_id" {
  description = "ID of the first NAT Gateway (the only one in single mode)."
  value       = aws_nat_gateway.this[0].id
}

output "nat_gateway_ids" {
  description = "IDs of the configured NAT Gateways."
  value       = aws_nat_gateway.this[*].id
}

output "eks_auth_endpoint_id" {
  description = "ID of the EKS Auth API interface endpoint, or null when disabled."
  value       = var.enable_eks_auth_endpoint ? aws_vpc_endpoint.eks_auth[0].id : null
}

output "eks_auth_endpoint_security_group_id" {
  description = "Security group ID for the EKS Auth API endpoint, or null when disabled."
  value       = var.enable_eks_auth_endpoint ? aws_security_group.eks_auth_endpoint[0].id : null
}
