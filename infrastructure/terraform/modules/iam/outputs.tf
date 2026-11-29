output "eks_cluster_role_name" {
  description = "Name of the IAM role for the EKS control plane."
  value       = aws_iam_role.eks_cluster.name
}

output "eks_cluster_role_arn" {
  description = "ARN of the IAM role for the EKS control plane."
  value       = aws_iam_role.eks_cluster.arn
}

output "eks_node_role_name" {
  description = "Name of the IAM role for the EKS managed node group."
  value       = aws_iam_role.eks_node.name
}

output "eks_node_role_arn" {
  description = "ARN of the IAM role for the EKS managed node group."
  value       = aws_iam_role.eks_node.arn
}

output "vpc_cni_role_name" {
  description = "Name of the IAM role for the VPC CNI add-on through EKS Pod Identity."
  value       = aws_iam_role.vpc_cni.name
}

output "vpc_cni_role_arn" {
  description = "ARN of the IAM role for the VPC CNI add-on through EKS Pod Identity."
  value       = aws_iam_role.vpc_cni.arn
}

output "ebs_csi_role_name" {
  description = "Name of the IAM role for the EBS CSI controller through EKS Pod Identity."
  value       = aws_iam_role.ebs_csi.name
}

output "ebs_csi_role_arn" {
  description = "ARN of the IAM role for the EBS CSI controller through EKS Pod Identity."
  value       = aws_iam_role.ebs_csi.arn
}

output "aws_load_balancer_controller_role_arn" {
  description = "ARN of the AWS Load Balancer Controller Pod Identity role."
  value       = aws_iam_role.aws_load_balancer_controller.arn
}
