variable "name_prefix" {
  description = "Prefix used to name networking resources."
  type        = string
}

variable "vpc_cidr" {
  description = "IPv4 CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "availability_zone_count" {
  description = "Number of available Availability Zones and subnet pairs to use."
  type        = number
  default     = 2

  validation {
    condition     = var.availability_zone_count >= 1 && var.availability_zone_count == floor(var.availability_zone_count)
    error_message = "availability_zone_count must be a positive whole number."
  }
}

variable "public_subnet_cidrs" {
  description = "Public subnet CIDRs, ordered to match the discovered Availability Zones."
  type        = list(string)
  default     = ["10.0.0.0/20", "10.0.16.0/20"]

  validation {
    condition     = length(var.public_subnet_cidrs) >= var.availability_zone_count
    error_message = "Provide at least one public subnet CIDR for each Availability Zone."
  }
}

variable "private_subnet_cidrs" {
  description = "Private subnet CIDRs, ordered to match the discovered Availability Zones."
  type        = list(string)
  default     = ["10.0.32.0/20", "10.0.48.0/20"]

  validation {
    condition     = length(var.private_subnet_cidrs) >= var.availability_zone_count
    error_message = "Provide at least one private subnet CIDR for each Availability Zone."
  }
}

variable "nat_gateway_mode" {
  description = "Use one shared NAT Gateway or one NAT Gateway in each Availability Zone."
  type        = string
  default     = "single"

  validation {
    condition     = contains(["single", "per_az"], var.nat_gateway_mode)
    error_message = "nat_gateway_mode must be either single or per_az."
  }
}

variable "aws_region" {
  description = "AWS region used to build regional interface endpoint service names."
  type        = string
}

variable "enable_eks_auth_endpoint" {
  description = "Create the EKS Auth API interface endpoint required by Pod Identity agents in private subnets."
  type        = bool
  default     = true
}

variable "eks_auth_endpoint_private_dns_enabled" {
  description = "Enable private DNS for the EKS Auth API interface endpoint."
  type        = bool
  default     = true
}

variable "common_tags" {
  description = "Common tags applied to networking resources."
  type        = map(string)
  default     = {}
}
