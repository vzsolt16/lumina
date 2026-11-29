module "eks" {
  source = "../../modules/eks"

  cluster_name                          = "${local.name_prefix}-eks"
  node_group_name                       = "${local.name_prefix}-managed-nodes"
  cluster_role_arn                      = module.iam.eks_cluster_role_arn
  node_role_arn                         = module.iam.eks_node_role_arn
  vpc_cni_role_arn                      = module.iam.vpc_cni_role_arn
  ebs_csi_role_arn                      = module.iam.ebs_csi_role_arn
  aws_load_balancer_controller_role_arn = module.iam.aws_load_balancer_controller_role_arn
  bastion_security_group_id             = module.bastion.security_group_id
  private_subnet_ids                    = module.networking.private_subnet_ids

  kubernetes_version               = var.eks_kubernetes_version
  authentication_mode              = var.eks_authentication_mode
  pod_identity_agent_addon_version = var.eks_pod_identity_agent_addon_version
  vpc_cni_addon_version            = var.eks_vpc_cni_addon_version
  ebs_csi_addon_version            = var.eks_ebs_csi_addon_version
  upgrade_support_type             = var.eks_upgrade_support_type
  endpoint_public_access           = var.eks_endpoint_public_access
  endpoint_public_access_cidrs     = var.eks_endpoint_public_access_cidrs
  cluster_enabled_log_types        = var.eks_cluster_enabled_log_types
  cluster_log_retention_days       = var.eks_cluster_log_retention_days
  instance_types                   = var.eks_node_instance_types
  desired_node_count               = var.eks_desired_node_count
  min_node_count                   = var.eks_min_node_count
  max_node_count                   = var.eks_max_node_count
  node_disk_size                   = var.eks_node_disk_size
  common_tags                      = local.common_tags

  depends_on = [module.iam]
}
