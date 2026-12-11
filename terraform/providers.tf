terraform {
  required_version = ">= 1.15.0, < 2.0.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.23.0, < 7.0.0"
    }
  }
}

provider "aws" {
  region  = var.aws_region
  profile = "revamp-devops"

  default_tags {
    tags = {
      Project     = "revamp-devops"
      Environment = "internship"
      ManagedBy   = "Terraform"
    }
  }
}
