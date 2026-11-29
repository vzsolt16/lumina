data "aws_partition" "current" {}

data "aws_ssm_parameter" "al2023_ami" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

resource "aws_iam_role" "this" {
  name        = "${var.name_prefix}-eks-bastion-role"
  description = "Systems Manager access role for the ${var.name_prefix} EKS administrative bastion."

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
    Name = "${var.name_prefix}-eks-bastion-role"
  })
}

resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.this.name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "this" {
  name = "${var.name_prefix}-eks-bastion-profile"
  role = aws_iam_role.this.name

  tags = merge(var.common_tags, {
    Name = "${var.name_prefix}-eks-bastion-profile"
  })
}

resource "aws_security_group" "this" {
  name_prefix = "${var.name_prefix}-eks-bastion-"
  description = "Session Manager administration host; optional SSH is CIDR restricted."
  vpc_id      = var.vpc_id
  egress      = []

  tags = merge(var.common_tags, {
    Name = "${var.name_prefix}-eks-bastion"
  })
}

resource "aws_vpc_security_group_egress_rule" "https" {
  security_group_id = aws_security_group.this.id
  description       = "HTTPS for private EKS API access and AWS Systems Manager through the VPC internet gateway."
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_ingress_rule" "ssh" {
  for_each = var.enable_ssh ? var.ssh_allowed_cidrs : toset([])

  security_group_id = aws_security_group.this.id
  description       = "Optional SSH from an explicitly approved IPv4 CIDR."
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
  cidr_ipv4         = each.value
}

resource "aws_instance" "this" {
  ami                         = data.aws_ssm_parameter.al2023_ami.value
  instance_type               = var.instance_type
  subnet_id                   = var.public_subnet_ids[0]
  associate_public_ip_address = true
  vpc_security_group_ids      = [aws_security_group.this.id]
  iam_instance_profile        = aws_iam_instance_profile.this.name
  key_name                    = var.enable_ssh ? var.ssh_key_name : null
  user_data_replace_on_change = true
  user_data = templatefile("${path.module}/user_data.sh.tftpl", {
    kubernetes_version = var.kubernetes_version
    aws_region         = var.aws_region
  })

  root_block_device {
    volume_type           = "gp3"
    volume_size           = var.root_disk_size_gib
    encrypted             = true
    delete_on_termination = true
  }

  tags = merge(var.common_tags, {
    Name      = "${var.name_prefix}-eks-bastion"
    Component = "eks-bastion"
  })

  depends_on = [aws_iam_role_policy_attachment.ssm]
}
