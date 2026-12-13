variable "project_name" {
  description = "Name of the DevOps project"
  type        = string
  default     = "revamp-devops"
}

variable "aws_region" {
  description = "AWS region for infrastructure deployment"
  type        = string
  default     = "ap-south-1"
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t4g.small"
}

variable "availability_zone" {
  description = "Preferred AWS availability zone"
  type        = string
  default     = "ap-south-1a"
}

variable "root_volume_size" {
  description = "EC2 root volume size in GB"
  type        = number
  default     = 20
}

variable "app_port" {
  description = "Nginx application port"
  type        = number
  default     = 8080
}

variable "allowed_ssh_cidr" {
  description = "Trusted IPv4 CIDR allowed to access SSH"
  type        = string
}

variable "allowed_app_cidr" {
  description = "Trusted IPv4 CIDR allowed to access the application"
  type        = string
}

variable "public_key_path" {
  description = "Path to the SSH public key"
  type        = string
  default     = "~/.ssh/revamp-devops.pub"
}

variable "services" {
  description = "Microservices requiring ECR repositories"
  type        = set(string)

  default = [
    "user-service",
    "product-service",
    "order-service"
  ]
}
