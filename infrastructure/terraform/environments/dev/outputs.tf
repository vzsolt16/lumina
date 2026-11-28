output "aws_region" {
  description = "AWS region selected for this environment."
  value       = var.aws_region
}

output "name_prefix" {
  description = "Naming prefix for resources created by future modules."
  value       = local.name_prefix
}

output "common_tags" {
  description = "Common tags supplied to future infrastructure modules."
  value       = local.common_tags
}

output "vpc_id" {
  description = "ID of the dev VPC."
  value       = module.networking.vpc_id
}

output "vpc_cidr" {
  description = "CIDR block of the dev VPC."
  value       = module.networking.vpc_cidr
}

output "public_subnet_ids" {
  description = "IDs of the dev public subnets."
  value       = module.networking.public_subnet_ids
}

output "private_subnet_ids" {
  description = "IDs of the dev private subnets."
  value       = module.networking.private_subnet_ids
}

output "availability_zone_names" {
  description = "Availability Zones used by the dev VPC."
  value       = module.networking.availability_zone_names
}

output "internet_gateway_id" {
  description = "ID of the dev VPC Internet Gateway."
  value       = module.networking.internet_gateway_id
}

output "nat_gateway_id" {
  description = "ID of the dev NAT Gateway."
  value       = module.networking.nat_gateway_id
}

