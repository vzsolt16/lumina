output "cluster_name" {
  description = "Name of the EKS cluster."
  value       = aws_eks_cluster.this.name
}

output "cluster_arn" {
  description = "ARN of the EKS cluster."
  value       = aws_eks_cluster.this.arn
}

output "cluster_endpoint" {
  description = "Kubernetes API endpoint for the EKS cluster."
  value       = aws_eks_cluster.this.endpoint
}

output "cluster_security_group_id" {
  description = "EKS-managed cluster security group ID."
  value       = aws_eks_cluster.this.vpc_config[0].cluster_security_group_id
}

output "cluster_version" {
  description = "Kubernetes version configured for the EKS cluster."
  value       = aws_eks_cluster.this.version
}

output "node_group_name" {
  description = "Name of the managed node group."
  value       = aws_eks_node_group.this.node_group_name
}

output "node_group_arn" {
  description = "ARN of the managed node group."
  value       = aws_eks_node_group.this.arn
}

output "authentication_mode" {
  description = "EKS cluster authentication mode."
  value       = aws_eks_cluster.this.access_config[0].authentication_mode
}

output "pod_identity_agent_addon_name" {
  description = "EKS Pod Identity Agent add-on name."
  value       = aws_eks_addon.pod_identity_agent.addon_name
}

output "pod_identity_agent_addon_version" {
  description = "EKS Pod Identity Agent add-on version."
  value       = aws_eks_addon.pod_identity_agent.addon_version
}

output "vpc_cni_addon_name" {
  description = "Amazon VPC CNI add-on name."
  value       = aws_eks_addon.vpc_cni.addon_name
}

output "vpc_cni_addon_version" {
  description = "Amazon VPC CNI add-on version."
  value       = aws_eks_addon.vpc_cni.addon_version
}

output "vpc_cni_pod_identity_association_id" {
  description = "EKS Pod Identity association ID for kube-system/aws-node."
  value       = aws_eks_pod_identity_association.vpc_cni.association_id
}

output "ebs_csi_addon_name" {
  description = "Amazon EBS CSI managed add-on name."
  value       = aws_eks_addon.ebs_csi.addon_name
}

output "ebs_csi_addon_version" {
  description = "Amazon EBS CSI managed add-on version."
  value       = aws_eks_addon.ebs_csi.addon_version
}

output "ebs_csi_pod_identity_association_id" {
  description = "EKS Pod Identity association ID for kube-system/ebs-csi-controller-sa."
  value       = aws_eks_pod_identity_association.ebs_csi.association_id
}

output "aws_load_balancer_controller_pod_identity_association_id" {
  description = "Pod Identity association ID for kube-system/aws-load-balancer-controller."
  value       = aws_eks_pod_identity_association.aws_load_balancer_controller.association_id
}
