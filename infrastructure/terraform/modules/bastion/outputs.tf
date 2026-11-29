output "instance_id" {
  description = "ID of the EKS administrative bastion instance."
  value       = aws_instance.this.id
}

output "private_ip" {
  description = "Private IPv4 address of the bastion."
  value       = aws_instance.this.private_ip
}

output "public_ip" {
  description = "Public IPv4 address of the bastion, if assigned."
  value       = aws_instance.this.public_ip
}

output "security_group_id" {
  description = "Security group ID attached to the bastion."
  value       = aws_security_group.this.id
}

output "iam_role_arn" {
  description = "IAM role ARN assumed by the bastion instance profile."
  value       = aws_iam_role.this.arn
}

output "iam_role_name" {
  description = "IAM role name assumed by the bastion instance profile."
  value       = aws_iam_role.this.name
}
