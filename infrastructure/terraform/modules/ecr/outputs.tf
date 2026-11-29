output "repository_names" {
  description = "Map of image components to ECR repository names."
  value       = { for component, repository in aws_ecr_repository.this : component => repository.name }
}

output "repository_urls" {
  description = "Map of image components to ECR repository URLs."
  value       = { for component, repository in aws_ecr_repository.this : component => repository.repository_url }
}

output "repository_arns" {
  description = "Map of image components to ECR repository ARNs."
  value       = { for component, repository in aws_ecr_repository.this : component => repository.arn }
}
