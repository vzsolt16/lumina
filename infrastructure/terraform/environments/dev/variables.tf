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

variable "enable_eks_auth_endpoint" {
  description = "Create the EKS Auth API interface endpoint needed for Pod Identity in private subnets."
  type        = bool
  default     = true
}

variable "eks_auth_endpoint_private_dns_enabled" {
  description = "Enable private DNS for the EKS Auth API endpoint."
  type        = bool
  default     = true
}

variable "ecr_image_tag_mutability" {
  description = "Whether ECR image tags can be overwritten."
  type        = string
  default     = "IMMUTABLE"
}

variable "ecr_keep_tagged_image_count" {
  description = "Maximum number of recent tagged images to retain per ECR repository."
  type        = number
  default     = 30
}

variable "ecr_untagged_image_retention_days" {
  description = "Days to retain untagged images in each ECR repository."
  type        = number
  default     = 14
}

variable "eks_kubernetes_version" {
  description = "Kubernetes minor version for the dev EKS cluster."
  type        = string
  default     = "1.37"
}

variable "eks_authentication_mode" {
  description = "EKS authentication mode; API_AND_CONFIG_MAP enables access entries and legacy aws-auth mapping."
  type        = string
  default     = "API_AND_CONFIG_MAP"
}

variable "eks_pod_identity_agent_addon_version" {
  description = "Optional pinned compatible EKS Pod Identity Agent version; null selects the latest compatible version."
  type        = string
  default     = null
}

variable "eks_vpc_cni_addon_version" {
  description = "Optional pinned compatible VPC CNI version; null selects the latest compatible version."
  type        = string
  default     = null
}

variable "eks_ebs_csi_addon_version" {
  description = "Optional pinned compatible EBS CSI add-on version; null selects the latest version for the configured Kubernetes version."
  type        = string
  default     = null
}

variable "eks_upgrade_support_type" {
  description = "EKS version support policy; STANDARD avoids extended support fees but permits automatic upgrade after standard support."
  type        = string
  default     = "STANDARD"
}

variable "eks_endpoint_public_access" {
  description = "Enable public access to the Kubernetes API endpoint. Private access remains enabled."
  type        = bool
  default     = false
}

variable "eks_endpoint_public_access_cidrs" {
  description = "Explicit IPv4 CIDRs allowed to reach the public Kubernetes API endpoint. Required when public access is enabled."
  type        = list(string)
  default     = []

  validation {
    condition     = !var.eks_endpoint_public_access || length(var.eks_endpoint_public_access_cidrs) > 0
    error_message = "Set eks_endpoint_public_access_cidrs to explicit trusted IPv4 ranges when enabling public endpoint access."
  }
}

variable "eks_cluster_enabled_log_types" {
  description = "EKS control plane log categories to enable."
  type        = list(string)
  default     = ["api", "audit", "authenticator"]
}

variable "eks_cluster_log_retention_days" {
  description = "Retention in days for EKS control plane CloudWatch logs."
  type        = number
  default     = 14
}

variable "eks_node_instance_types" {
  description = "EC2 instance types for the dev managed node group."
  type        = list(string)
  default     = ["t3.medium"]
}

variable "eks_desired_node_count" {
  description = "Desired nodes in the dev managed node group."
  type        = number
  default     = 2
}

variable "eks_min_node_count" {
  description = "Minimum nodes in the dev managed node group."
  type        = number
  default     = 1
}

variable "eks_max_node_count" {
  description = "Maximum nodes in the dev managed node group."
  type        = number
  default     = 2
}

variable "eks_node_disk_size" {
  description = "Root disk size in GiB for each dev managed node."
  type        = number
  default     = 30
}

variable "bastion_instance_type" {
  description = "EC2 instance type for the EKS administrative bastion."
  type        = string
  default     = "t3.small"
}

variable "bastion_root_disk_size_gib" {
  description = "Encrypted root disk size for the EKS administrative bastion."
  type        = number
  default     = 20
}

variable "bastion_enable_ssh" {
  description = "Allow optional SSH access to the bastion. Session Manager is the default connection method."
  type        = bool
  default     = false
}

variable "bastion_ssh_allowed_cidrs" {
  description = "Explicit trusted IPv4 CIDRs allowed to SSH when bastion_enable_ssh is true."
  type        = set(string)
  default     = []
}

variable "bastion_ssh_key_name" {
  description = "Existing EC2 key pair name required only when SSH is enabled."
  type        = string
  default     = null
}

