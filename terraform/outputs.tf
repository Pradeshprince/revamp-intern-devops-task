# AWS deployment region
output "aws_region" {
  description = "AWS deployment region"
  value       = var.aws_region
}

# EC2 instance ID
output "ec2_instance_id" {
  description = "ID of the EC2 instance"
  value       = aws_instance.app.id
}

# EC2 public IP address
output "ec2_public_ip" {
  description = "Public IP address of the EC2 instance"
  value       = aws_instance.app.public_ip
}

# EC2 public DNS
output "ec2_public_dns" {
  description = "Public DNS of the EC2 instance"
  value       = aws_instance.app.public_dns
}

# Security group ID
output "security_group_id" {
  description = "Application security group ID"
  value       = aws_security_group.app.id
}

# ECR repository URLs
output "ecr_repository_urls" {
  description = "ECR repository URLs for all microservices"
  value = {
    for name, repository in aws_ecr_repository.services :
    name => repository.repository_url
  }
}

# IAM role ARN
output "ec2_iam_role_arn" {
  description = "IAM role assigned to the EC2 instance"
  value       = aws_iam_role.ec2.arn
}

# SSH connection command
output "ssh_command" {
  description = "Command to connect to the EC2 server"
  value       = "ssh -i ${trimsuffix(pathexpand(var.public_key_path), ".pub")} ubuntu@${aws_instance.app.public_ip}"
}

# Application URL
output "application_url" {
  description = "Base URL for accessing the microservices"
  value       = "http://${aws_instance.app.public_ip}:${var.app_port}"
}

# Microservice API endpoints
output "api_endpoints" {
  description = "Public API endpoints through Nginx"
  value = {
    users    = "http://${aws_instance.app.public_ip}:${var.app_port}/api/users"
    products = "http://${aws_instance.app.public_ip}:${var.app_port}/api/products"
    orders   = "http://${aws_instance.app.public_ip}:${var.app_port}/api/orders"
  }
}
