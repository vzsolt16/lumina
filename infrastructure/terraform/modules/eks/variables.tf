variable "cluster_name" {
  description = "Name of the EKS cluster."
  type        = string
}

variable "node_group_name" {
  description = "Name of the managed node group."
  type        = string
}

variable "cluster_role_arn" {
  description = "ARN of the existing EKS cluster IAM role."
  type        = string
}

variable "node_role_arn" {
  description = "ARN of the existing EKS node IAM role."
  type        = string
}

variable "vpc_cni_role_arn" {
  description = "Existing IAM role ARN associated with the aws-node service account through EKS Pod Identity."
  type        = string
}

variable "ebs_csi_role_arn" {
  description = "Existing IAM role ARN associated with the ebs-csi-controller-sa service account through EKS Pod Identity."
  type        = string
}

variable "aws_load_balancer_controller_role_arn" {
  description = "IAM role ARN associated with kube-system/aws-load-balancer-controller through EKS Pod Identity."
  type        = string
}

variable "bastion_security_group_id" {
  description = "Security group permitted to reach the private Kubernetes API over HTTPS."
  type        = string
}

variable "authentication_mode" {
  description = "EKS authentication mode. API_AND_CONFIG_MAP supports access entries and aws-auth during migration."
  type        = string
  default     = "API_AND_CONFIG_MAP"

  validation {
    condition     = contains(["API", "API_AND_CONFIG_MAP", "CONFIG_MAP"], var.authentication_mode)
    error_message = "authentication_mode must be API, API_AND_CONFIG_MAP, or CONFIG_MAP."
  }
}

variable "pod_identity_agent_addon_version" {
  description = "Optional pinned EKS Pod Identity Agent add-on version; null selects the latest compatible version."
  type        = string
  default     = null
}

variable "vpc_cni_addon_version" {
  description = "Optional pinned VPC CNI add-on version; null selects the latest compatible version."
  type        = string
  default     = null
}

variable "ebs_csi_addon_version" {
  description = "Optional pinned EBS CSI add-on version; null selects the latest compatible version."
  type        = string
  default     = null
}

variable "private_subnet_ids" {
  description = "Private subnet IDs used by the cluster and managed nodes."
  type        = list(string)

  validation {
    condition     = length(var.private_subnet_ids) >= 2
    error_message = "EKS requires at least two private subnets in different Availability Zones."
  }
}

variable "kubernetes_version" {
  description = "Kubernetes minor version for the EKS cluster and managed node group."
  type        = string
  default     = "1.37"
}

variable "upgrade_support_type" {
  description = "EKS version support policy. STANDARD auto-upgrades after standard support; EXTENDED incurs a higher hourly fee."
  type        = string
  default     = "STANDARD"

  validation {
    condition     = contains(["STANDARD", "EXTENDED"], var.upgrade_support_type)
    error_message = "upgrade_support_type must be STANDARD or EXTENDED."
  }
}

variable "endpoint_public_access" {
  description = "Whether the EKS Kubernetes API endpoint is reachable from public networks. Private access always remains enabled."
  type        = bool
  default     = false
}

variable "endpoint_public_access_cidrs" {
  description = "Explicit IPv4 CIDRs allowed to reach the public Kubernetes API endpoint when it is enabled."
  type        = list(string)
  default     = []

  validation {
    condition     = !var.endpoint_public_access || length(var.endpoint_public_access_cidrs) > 0
    error_message = "Provide explicit public access CIDRs when endpoint_public_access is enabled."
  }

  validation {
    condition = alltrue([
      for cidr in var.endpoint_public_access_cidrs : can(cidrnetmask(cidr))
    ])
    error_message = "All endpoint_public_access_cidrs values must be valid IPv4 CIDR blocks."
  }
}

variable "cluster_enabled_log_types" {
  description = "EKS control plane log categories enabled for this cluster."
  type        = list(string)
  default     = ["api", "audit", "authenticator"]

  validation {
    condition = alltrue([
      for category in var.cluster_enabled_log_types : contains(
        ["api", "audit", "authenticator", "controllerManager", "scheduler"],
        category
      )
    ]) && length(distinct(var.cluster_enabled_log_types)) == length(var.cluster_enabled_log_types)
    error_message = "Log categories must be unique EKS control plane categories: api, audit, authenticator, controllerManager, or scheduler."
  }
}

variable "cluster_log_retention_days" {
  description = "CloudWatch retention period for EKS control plane logs."
  type        = number
  default     = 14

  validation {
    condition     = contains([1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1096, 1827, 2192, 2557, 2922, 3288, 3653], var.cluster_log_retention_days)
    error_message = "cluster_log_retention_days must be a supported CloudWatch Logs retention value."
  }
}

variable "instance_types" {
  description = "EC2 instance types available to the managed node group."
  type        = list(string)
  default     = ["t3.medium"]

  validation {
    condition     = length(var.instance_types) > 0
    error_message = "Provide at least one instance type for the managed node group."
  }
}

variable "desired_node_count" {
  description = "Desired number of nodes in the managed node group."
  type        = number
  default     = 2

  validation {
    condition     = var.desired_node_count >= var.min_node_count && var.desired_node_count <= var.max_node_count && var.desired_node_count == floor(var.desired_node_count)
    error_message = "desired_node_count must be a whole number between the configured minimum and maximum."
  }
}

variable "min_node_count" {
  description = "Minimum number of nodes in the managed node group."
  type        = number
  default     = 1

  validation {
    condition     = var.min_node_count >= 0 && var.min_node_count == floor(var.min_node_count)
    error_message = "min_node_count must be a non-negative whole number."
  }
}

variable "max_node_count" {
  description = "Maximum number of nodes in the managed node group."
  type        = number
  default     = 2

  validation {
    condition     = var.max_node_count >= var.min_node_count && var.max_node_count == floor(var.max_node_count)
    error_message = "max_node_count must be a whole number greater than or equal to min_node_count."
  }
}

variable "node_disk_size" {
  description = "Root disk size in GiB for each managed node."
  type        = number
  default     = 30

  validation {
    condition     = var.node_disk_size >= 1 && var.node_disk_size == floor(var.node_disk_size)
    error_message = "node_disk_size must be a positive whole number of GiB."
  }
}

variable "common_tags" {
  description = "Common tags applied to EKS and CloudWatch resources."
  type        = map(string)
  default     = {}
}
