module "bastion" {
  source = "../../modules/bastion"

  name_prefix        = local.name_prefix
  vpc_id             = module.networking.vpc_id
  public_subnet_ids  = module.networking.public_subnet_ids
  aws_region         = var.aws_region
  kubernetes_version = var.eks_kubernetes_version
  instance_type      = var.bastion_instance_type
  root_disk_size_gib = var.bastion_root_disk_size_gib
  enable_ssh         = var.bastion_enable_ssh
  ssh_allowed_cidrs  = var.bastion_ssh_allowed_cidrs
  ssh_key_name       = var.bastion_ssh_key_name
  common_tags        = local.common_tags
}
