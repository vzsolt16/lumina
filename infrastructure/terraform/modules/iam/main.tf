data "aws_partition" "current" {}

locals {
  managed_policy_arns = {
    cluster = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AmazonEKSClusterPolicy"
    worker  = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AmazonEKSWorkerNodePolicy"
    ecr     = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AmazonEC2ContainerRegistryPullOnly"
    cni     = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AmazonEKS_CNI_Policy"
    ebs_csi = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AmazonEBSCSIDriverPolicyV2"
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

resource "aws_iam_role" "ebs_csi" {
  name        = "${var.name_prefix}-eks-ebs-csi-role"
  description = "EKS Pod Identity role for the Amazon EBS CSI controller in ${var.name_prefix}."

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
          "aws:RequestTag/kubernetes-namespace"       = "kube-system"
          "aws:RequestTag/kubernetes-service-account" = "ebs-csi-controller-sa"
        }
      }
    }]
  })

  tags = merge(var.common_tags, {
    Name      = "${var.name_prefix}-eks-ebs-csi-role"
    Component = "ebs-csi"
  })
}

resource "aws_iam_role_policy_attachment" "ebs_csi" {
  role       = aws_iam_role.ebs_csi.name
  policy_arn = local.managed_policy_arns.ebs_csi
}

resource "aws_iam_policy" "aws_load_balancer_controller" {
  name        = "${var.name_prefix}-aws-load-balancer-controller-v3-7-0"
  description = "Official AWS Load Balancer Controller v3.7.0 policy."
  policy      = file("${path.module}/aws-load-balancer-controller-v3.7.0-policy.json")

  tags = merge(var.common_tags, {
    Name      = "${var.name_prefix}-aws-load-balancer-controller-policy"
    Component = "aws-load-balancer-controller"
  })
}

resource "aws_iam_role" "aws_load_balancer_controller" {
  name        = "${var.name_prefix}-aws-load-balancer-controller-role"
  description = "EKS Pod Identity role for the AWS Load Balancer Controller."

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "pods.eks.amazonaws.com"
      }
      Action = ["sts:AssumeRole", "sts:TagSession"]
      Condition = {
        StringEquals = {
          "aws:RequestTag/kubernetes-namespace"       = "kube-system"
          "aws:RequestTag/kubernetes-service-account" = "aws-load-balancer-controller"
        }
      }
    }]
  })

  tags = merge(var.common_tags, {
    Name      = "${var.name_prefix}-aws-load-balancer-controller-role"
    Component = "aws-load-balancer-controller"
  })
}

resource "aws_iam_role_policy_attachment" "aws_load_balancer_controller" {
  role       = aws_iam_role.aws_load_balancer_controller.name
  policy_arn = aws_iam_policy.aws_load_balancer_controller.arn
}
