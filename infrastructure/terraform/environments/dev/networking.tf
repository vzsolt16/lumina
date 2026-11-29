module "networking" {
  source = "../../modules/networking"

  name_prefix                           = local.name_prefix
  vpc_cidr                              = var.vpc_cidr
  availability_zone_count               = var.availability_zone_count
  nat_gateway_mode                      = var.nat_gateway_mode
  aws_region                            = var.aws_region
  enable_eks_auth_endpoint              = var.enable_eks_auth_endpoint
  eks_auth_endpoint_private_dns_enabled = var.eks_auth_endpoint_private_dns_enabled
  common_tags                           = local.common_tags
}
