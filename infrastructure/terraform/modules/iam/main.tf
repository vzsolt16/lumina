data "aws_partition" "current" {}

locals {
  managed_policy_arns = {
    cluster = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AmazonEKSClusterPolicy"
    worker  = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AmazonEKSWorkerNodePolicy"
    ecr     = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AmazonEC2ContainerRegistryPullOnly"
    cni     = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AmazonEKS_CNI_Policy"
  }
}

resource "aws_iam_role" "eks_cluster" {
  name        = "${var.name_prefix}-eks-cluster-role"
  description = "EKS control plane role for ${var.name_prefix}."

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "eks.amazonaws.com"
      }
      Action = "sts:AssumeRole"
    }]
  })

  tags = merge(var.common_tags, {
    Name = "${var.name_prefix}-eks-cluster-role"
  })
}

resource "aws_iam_role_policy_attachment" "eks_cluster" {
  role       = aws_iam_role.eks_cluster.name
  policy_arn = local.managed_policy_arns.cluster
}

resource "aws_iam_role" "eks_node" {
  name        = "${var.name_prefix}-eks-node-role"
  description = "Managed EC2 node group role for ${var.name_prefix}."

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "ec2.amazonaws.com"
      }
      Action = "sts:AssumeRole"
    }]
  })

  tags = merge(var.common_tags, {
    Name = "${var.name_prefix}-eks-node-role"
  })
}

resource "aws_iam_role_policy_attachment" "eks_node_worker" {
  role       = aws_iam_role.eks_node.name
  policy_arn = local.managed_policy_arns.worker
}

resource "aws_iam_role_policy_attachment" "eks_node_ecr" {
  role       = aws_iam_role.eks_node.name
  policy_arn = local.managed_policy_arns.ecr
}

resource "aws_iam_role" "vpc_cni" {
  name        = "${var.name_prefix}-eks-vpc-cni-role"
  description = "EKS Pod Identity role for the Amazon VPC CNI add-on in ${var.name_prefix}."

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "pods.eks.amazonaws.com"
      }
      Action = [
        "sts:AssumeRole",
        "sts:TagSession"
      ]
      Condition = {
        StringEquals = {
          "aws:RequestTag/kubernetes-namespace"       = var.vpc_cni_namespace
          "aws:RequestTag/kubernetes-service-account" = var.vpc_cni_service_account
        }
      }
    }]
  })

  tags = merge(var.common_tags, {
    Name      = "${var.name_prefix}-eks-vpc-cni-role"
    Component = "vpc-cni"
  })
}

resource "aws_iam_role_policy_attachment" "vpc_cni" {
  role       = aws_iam_role.vpc_cni.name
  policy_arn = local.managed_policy_arns.cni
}
