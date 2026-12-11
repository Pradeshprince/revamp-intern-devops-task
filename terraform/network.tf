# Retrieve existing default VPC
data "aws_vpc" "default" {
  default = true
}

# Retrieve default subnet in the selected AZ
data "aws_subnet" "selected" {
  vpc_id            = data.aws_vpc.default.id
  availability_zone = var.availability_zone
  default_for_az    = true
}

# Security group for the EC2 instance
resource "aws_security_group" "app" {
  name        = "${var.project_name}-sg"
  description = "Security group for microservices deployment"
  vpc_id      = data.aws_vpc.default.id

  tags = {
    Name = "${var.project_name}-sg"
  }
}

# Allow SSH from trusted IP addresses
resource "aws_vpc_security_group_ingress_rule" "ssh" {
  security_group_id = aws_security_group.app.id
  description       = "SSH from trusted IP"
  cidr_ipv4         = var.allowed_ssh_cidr
  from_port         = 22
  to_port           = 22
  ip_protocol       = "tcp"
}

# Allow access to Nginx
resource "aws_vpc_security_group_ingress_rule" "application" {
  security_group_id = aws_security_group.app.id
  description       = "Application API access"
  cidr_ipv4         = var.allowed_app_cidr
  from_port         = var.app_port
  to_port           = var.app_port
  ip_protocol       = "tcp"
}

# Allow outbound internet access
resource "aws_vpc_security_group_egress_rule" "outbound" {
  security_group_id = aws_security_group.app.id
  description       = "Outbound connectivity"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}
