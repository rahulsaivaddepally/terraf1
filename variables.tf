# AWS REGION

variable "aws_region" {
  description = "AWS Region"
  type        = string
}

# VPC CIDR

variable "vpc_cidr" {
  description = "CIDR block for VPC"
  type        = string
}

# PUBLIC SUBNET CIDR

variable "public_subnet_cidr" {
  description = "CIDR block for public subnet"
  type        = string
}

# PRIVATE SUBNET CIDR

variable "private_subnet_cidr" {
  description = "CIDR block for private subnet"
  type        = string
}

# AVAILABILITY ZONE

variable "availability_zone" {
  description = "Availability Zone"
  type        = string
}

# EC2 INSTANCE TYPE

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
}

# SSH SOURCE IP

variable "admin_ip_cidr" {
  description = "Public IP allowed to SSH into public EC2"
  type        = string
}

# KEY PAIR NAME

variable "key_pair_name" {
  description = "EC2 key pair name"
  type        = string
}

# RESOURCE NAME PREFIX

variable "project_name" {
  description = "Project name used for resource tags"
  type        = string
}