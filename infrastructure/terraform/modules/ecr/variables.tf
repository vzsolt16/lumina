variable "backend_repository_name" {
  description = "Full ECR repository name for the Lumina backend image."
  type        = string
}

variable "frontend_repository_name" {
  description = "Full ECR repository name for the Lumina frontend image."
  type        = string
}

variable "image_tag_mutability" {
  description = "Whether image tags can be overwritten. Immutable tags work well with commit-based tags."
  type        = string
  default     = "IMMUTABLE"

  validation {
    condition     = contains(["IMMUTABLE", "MUTABLE"], var.image_tag_mutability)
    error_message = "image_tag_mutability must be IMMUTABLE or MUTABLE."
  }
}

variable "keep_tagged_image_count" {
  description = "Maximum number of most recently pushed tagged images to retain in each repository."
  type        = number
  default     = 30

  validation {
    condition     = var.keep_tagged_image_count >= 1 && var.keep_tagged_image_count == floor(var.keep_tagged_image_count)
    error_message = "keep_tagged_image_count must be a positive whole number."
  }
}

variable "untagged_image_retention_days" {
  description = "Number of days to keep untagged images before expiring them."
  type        = number
  default     = 14

  validation {
    condition     = var.untagged_image_retention_days >= 1 && var.untagged_image_retention_days == floor(var.untagged_image_retention_days)
    error_message = "untagged_image_retention_days must be a positive whole number."
  }
}

variable "common_tags" {
  description = "Common tags applied to ECR resources."
  type        = map(string)
  default     = {}
}
