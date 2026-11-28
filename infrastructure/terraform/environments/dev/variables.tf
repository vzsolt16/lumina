variable "aws_region" {
  description = "AWS region for dev infrastructure."
  type        = string
  default     = "eu-north-1"
}

variable "project_name" {
  description = "Project name used in resource names and tags."
  type        = string
  default     = "lumina"
}

variable "environment" {
  description = "Deployment environment name."
  type        = string
  default     = "dev"
}

variable "resource_suffix" {
  description = "Suffix added to project resource names where appropriate."
  type        = string
  default     = "zsolt"
}

variable "common_tags" {
  description = "Additional tags applied to resources in this environment."
  type        = map(string)
  default     = {}
}

variable "vpc_cidr" {
  description = "IPv4 CIDR block for the dev VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "availability_zone_count" {
  description = "Number of Availability Zones to use for dev networking."
  type        = number
  default     = 2
}

variable "nat_gateway_mode" {
  description = "NAT Gateway topology: one shared gateway or one per Availability Zone."
  type        = string
  default     = "single"
}

