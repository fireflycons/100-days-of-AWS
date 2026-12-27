
terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }

    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }

    local = {
      source  = "hashicorp/local"
      version = "~> 2.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"

  skip_credentials_validation = true
  skip_requesting_account_id  = true
  s3_use_path_style           = true

  endpoints {
    ec2 = "http://aws:4566"
    sts = "http://aws:4566"
  }
}

variable "infrastructure_prefix" {
  description = "Prefix used for resource names"
  type        = string

  default = "devops"

  validation {
    condition = contains(
      ["devops", "xfusion", "datacenter", "nautilus"],
      var.infrastructure_prefix
    )
    error_message = "infrastructure_prefix must be one of: devops, xfusion, datacenter, nautilus"
  }
}

# Get the default VPC
data "aws_vpc" "default" {
  default = true
}

# Get the default security group
data "aws_security_group" "default" {
  name   = "default"
  vpc_id = data.aws_vpc.default.id
}

# Generate RSA private key
resource "tls_private_key" "rsa" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

# Create AWS key pair
resource "aws_key_pair" "kp" {
  key_name   = "${var.infrastructure_prefix}-kp"
  key_type   = "rsa"
  public_key = tls_private_key.rsa.public_key_openssh
}

# Save private key locally
resource "local_file" "private_key" {
  content         = tls_private_key.rsa.private_key_pem
  filename        = "${path.module}/${var.infrastructure_prefix}-kp.pem"
  file_permission = "0600"
}

# Create EC2 instance
resource "aws_instance" "ec2_instance" {
  ami           = "ami-0c101f26f147fa7fd"
  instance_type = "t2.micro"
  key_name      = aws_key_pair.kp.key_name

  vpc_security_group_ids = [
    data.aws_security_group.default.id
  ]

  tags = {
    Name = "${var.infrastructure_prefix}-ec2"
  }
}

# Outputs
output "instance_id" {
  description = "EC2 instance ID"
  value       = aws_instance.ec2_instance.id
}

output "public_ip" {
  description = "EC2 public IP address"
  value       = aws_instance.ec2_instance.public_ip
}

output "key_pair_name" {
  description = "AWS key pair name"
  value       = aws_key_pair.kp.key_name
}
