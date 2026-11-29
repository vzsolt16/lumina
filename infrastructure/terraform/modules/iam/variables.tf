variable "name_prefix" {
  description = "Prefix used to name IAM roles."
  type        = string
}

variable "common_tags" {
  description = "Common tags applied to IAM roles."
  type        = map(string)
  default     = {}
}

variable "vpc_cni_namespace" {
  description = "Kubernetes namespace permitted to use the VPC CNI Pod Identity role."
  type        = string
  default     = "kube-system"
}

variable "vpc_cni_service_account" {
  description = "Kubernetes service account permitted to use the VPC CNI Pod Identity role."
  type        = string
  default     = "aws-node"
}
