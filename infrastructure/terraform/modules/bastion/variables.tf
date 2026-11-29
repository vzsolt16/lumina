variable "name_prefix" {
  description = "Prefix used to name bastion resources."
  type        = string
}

variable "vpc_id" {
  description = "VPC where the bastion security group is created."
  type        = string
}

variable "public_subnet_ids" {
  description = "Public subnets where the bastion may be placed. The first subnet is used."
  type        = list(string)

  validation {
    condition     = length(var.public_subnet_ids) > 0
    error_message = "Provide at least one public subnet for the bastion."
  }
}

variable "aws_region" {
  description = "AWS Region used by the bastion's AWS CLI configuration."
  type        = string
}

variable "kubernetes_version" {
  description = "EKS Kubernetes minor version used to install a matching kubectl client."
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type for the administrative bastion."
  type        = string
  default     = "t3.small"
}

variable "root_disk_size_gib" {
  description = "Encrypted root EBS volume size in GiB."
  type        = number
  default     = 20

  validation {
    condition     = var.root_disk_size_gib >= 8 && var.root_disk_size_gib == floor(var.root_disk_size_gib)
    error_message = "root_disk_size_gib must be a whole number of at least 8 GiB."
  }
}

variable "enable_ssh" {
  description = "Enable SSH ingress in addition to Session Manager. Disabled by default."
  type        = bool
  default     = false
}

variable "ssh_allowed_cidrs" {
  description = "Explicit IPv4 CIDRs permitted to connect by SSH when enable_ssh is true."
  type        = set(string)
  default     = []

  validation {
    condition     = !var.enable_ssh || length(var.ssh_allowed_cidrs) > 0
    error_message = "Provide explicit ssh_allowed_cidrs when enabling SSH."
  }

  validation {
    condition     = alltrue([for cidr in var.ssh_allowed_cidrs : can(cidrnetmask(cidr))])
    error_message = "All ssh_allowed_cidrs values must be valid IPv4 CIDR blocks."
  }
}

variable "ssh_key_name" {
  description = "Existing EC2 key pair name required only when SSH is enabled. Terraform does not create the key pair."
  type        = string
  default     = null

  validation {
    condition     = !var.enable_ssh || (var.ssh_key_name != null && trimspace(var.ssh_key_name) != "")
    error_message = "Set ssh_key_name to an existing EC2 key pair when enabling SSH."
  }
}

variable "common_tags" {
  description = "Common tags applied to bastion resources."
  type        = map(string)
  default     = {}
}
