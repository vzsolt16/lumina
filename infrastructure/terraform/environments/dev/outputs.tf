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

output "eks_auth_endpoint_id" {
  description = "ID of the EKS Auth API interface endpoint, or null when disabled."
  value       = module.networking.eks_auth_endpoint_id
}

output "eks_auth_endpoint_security_group_id" {
  description = "Security group for the EKS Auth API interface endpoint, or null when disabled."
  value       = module.networking.eks_auth_endpoint_security_group_id
}

output "ecr_repository_names" {
  description = "ECR repository names for the backend and frontend images."
  value       = module.ecr.repository_names
}

output "ecr_repository_urls" {
  description = "ECR repository URLs for the backend and frontend images."
  value       = module.ecr.repository_urls
}

output "ecr_repository_arns" {
  description = "ECR repository ARNs for the backend and frontend images."
  value       = module.ecr.repository_arns
}

output "eks_cluster_role_arn" {
  description = "IAM role ARN for the future EKS control plane."
  value       = module.iam.eks_cluster_role_arn
}

output "eks_node_role_arn" {
  description = "IAM role ARN for the future EKS managed node group."
  value       = module.iam.eks_node_role_arn
}

output "vpc_cni_role_arn" {
  description = "IAM role ARN for the future VPC CNI Pod Identity association."
  value       = module.iam.vpc_cni_role_arn
}

output "ebs_csi_role_arn" {
  description = "IAM role ARN for the EBS CSI controller Pod Identity association."
  value       = module.iam.ebs_csi_role_arn
}

output "aws_load_balancer_controller_role_arn" {
  description = "IAM role ARN for kube-system/aws-load-balancer-controller Pod Identity."
  value       = module.iam.aws_load_balancer_controller_role_arn
}

output "aws_load_balancer_controller_pod_identity_association_id" {
  description = "Pod Identity association ID for kube-system/aws-load-balancer-controller."
  value       = module.eks.aws_load_balancer_controller_pod_identity_association_id
}

output "eks_cluster_name" {
  description = "Name of the dev EKS cluster."
  value       = module.eks.cluster_name
}

output "eks_cluster_arn" {
  description = "ARN of the dev EKS cluster."
  value       = module.eks.cluster_arn
}

output "eks_cluster_endpoint" {
  description = "Kubernetes API endpoint for the dev EKS cluster."
  value       = module.eks.cluster_endpoint
}

output "eks_cluster_security_group_id" {
  description = "EKS-managed security group ID for the dev cluster."
  value       = module.eks.cluster_security_group_id
}

output "eks_cluster_version" {
  description = "Kubernetes version configured for the dev EKS cluster."
  value       = module.eks.cluster_version
}

output "eks_node_group_name" {
  description = "Name of the dev managed node group."
  value       = module.eks.node_group_name
}

output "eks_node_group_arn" {
  description = "ARN of the dev managed node group."
  value       = module.eks.node_group_arn
}

output "eks_authentication_mode" {
  description = "Authentication mode configured for the dev EKS cluster."
  value       = module.eks.authentication_mode
}

output "eks_pod_identity_agent_addon_name" {
  description = "EKS Pod Identity Agent managed add-on name."
  value       = module.eks.pod_identity_agent_addon_name
}

output "eks_pod_identity_agent_addon_version" {
  description = "EKS Pod Identity Agent managed add-on version."
  value       = module.eks.pod_identity_agent_addon_version
}

output "eks_vpc_cni_addon_name" {
  description = "Amazon VPC CNI managed add-on name."
  value       = module.eks.vpc_cni_addon_name
}

output "eks_vpc_cni_addon_version" {
  description = "Amazon VPC CNI managed add-on version."
  value       = module.eks.vpc_cni_addon_version
}

output "eks_vpc_cni_pod_identity_association_id" {
  description = "Pod Identity association ID for kube-system/aws-node."
  value       = module.eks.vpc_cni_pod_identity_association_id
}

output "eks_ebs_csi_addon_name" {
  description = "Amazon EBS CSI managed add-on name."
  value       = module.eks.ebs_csi_addon_name
}

output "eks_ebs_csi_addon_version" {
  description = "Amazon EBS CSI managed add-on version."
  value       = module.eks.ebs_csi_addon_version
}

output "eks_ebs_csi_pod_identity_association_id" {
  description = "Pod Identity association ID for kube-system/ebs-csi-controller-sa."
  value       = module.eks.ebs_csi_pod_identity_association_id
}

output "bastion_instance_id" {
  description = "ID of the EKS administrative bastion instance."
  value       = module.bastion.instance_id
}

output "bastion_private_ip" {
  description = "Private IPv4 address of the bastion."
  value       = module.bastion.private_ip
}

output "bastion_public_ip" {
  description = "Public IPv4 address of the bastion."
  value       = module.bastion.public_ip
}

output "bastion_security_group_id" {
  description = "Security group ID attached to the bastion."
  value       = module.bastion.security_group_id
}

output "bastion_iam_role_arn" {
  description = "IAM role ARN assumed by the bastion instance profile."
  value       = module.bastion.iam_role_arn
}

output "eks_bastion_access_entry_principal_arn" {
  description = "IAM role ARN registered in the EKS bastion access entry."
  value       = aws_eks_access_entry.bastion.principal_arn
}

