variable "aws_region" {
  description = "AWS Region where resources will be created"
  type        = string
}

variable "project_name" {
  description = "Prefix used for AWS resource names"
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
}

variable "subnet_cidrs" {
  description = "CIDR blocks for public and private subnets"
  type        = map(string)
}

variable "availability_zone" {
  description = "Availability Zone for both subnets"
  type        = string
}

variable "instance_types" {
  description = "Instance types for public and private EC2"
  type        = map(string)
}

variable "admin_ip_cidr" {
  description = "Public IPv4 address allowed to SSH into public EC2"
  type        = string

  validation {
    condition = (
      can(cidrhost(var.admin_ip_cidr, 0)) &&
      endswith(var.admin_ip_cidr, "/32")
    )
    error_message = "Enter a valid IPv4 address with /32, such as 203.0.113.10/32."
  }
}

variable "key_pair_name" {
  description = "Name of the EC2 SSH key pair"
  type        = string
}
