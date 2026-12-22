terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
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
    region = "ca-west-1"
  
}

resource "aws_vpc" "rahul" {
    cidr_block = "10.0.0.0/16"
    instance_tenancy = "default"
    enable_dns_hostnames =   "true"
    tags = {
        Name = "rahul_terra_vpc"
    }
}

resource "aws_subnet" "rahul_public_subnet" {
  vpc_id                  = aws_vpc.rahul.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "ca-west-1a"
  map_public_ip_on_launch = true

  tags = {
    Name = "rahul-public-subnet"
  }
}

resource "aws_subnet" "rahul_private_subnet" {
  vpc_id                  = aws_vpc.rahul.id
  cidr_block              = "10.0.2.0/24"
  availability_zone       = "ca-west-1a"
  map_public_ip_on_launch = false

  tags = {
    Name = "rahul-private-subnet"
  }
}

resource "aws_internet_gateway" "rahul_igw" {
  vpc_id = aws_vpc.rahul.id

  tags = {
    Name = "rahul-ter-igw"
  }
}

resource "aws_route_table" "rahul_public_rt" {
  vpc_id = aws_vpc.rahul.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.rahul_igw.id
  }

  tags = {
    Name = "rahul-public-route-table"
  }
}

resource "aws_route_table_association" "public_assoc" {
  subnet_id      = aws_subnet.rahul_public_subnet.id
  route_table_id = aws_route_table.rahul_public_rt.id
}

resource "aws_eip" "nat_eip" {
  domain = "vpc"

  tags = {
    Name = "nat-elastic-ip"
  }
}

resource "aws_nat_gateway" "my_nat" {
  allocation_id = aws_eip.nat_eip.id
  subnet_id     = aws_subnet.rahul_public_subnet.id

  depends_on = [
    aws_internet_gateway.rahul_igw,
    aws_route_table_association.public_assoc
  ]

  tags = {
    Name = "rahul-terraform-nat-gateway"
  }
}

resource "aws_route_table" "private_rt" {
  vpc_id = aws_vpc.rahul.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.my_nat.id
  }

  tags = {
    Name = "rahul-private-route-table"
  }
}

resource "aws_route_table_association" "private_assoc" {
  subnet_id      = aws_subnet.rahul_private_subnet.id
  route_table_id = aws_route_table.private_rt.id
}

resource "aws_security_group" "rahul_public_sg" {
  name        = "rahul-public-sg"
  description = "Security group for public EC2"
  vpc_id      = aws_vpc.rahul.id

  tags = {
    Name = "rahul-publ-security-group"
  }
}

variable "admin_ip_cidr" {
  description = "Your public IPv4 address with /32"
  type        = string
}

resource "aws_vpc_security_group_ingress_rule" "public_ssh" {
  security_group_id = aws_security_group.rahul_public_sg.id
  cidr_ipv4         = var.admin_ip_cidr
  from_port         = 22
  to_port           = 22
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "public_outbound" {
  security_group_id = aws_security_group.rahul_public_sg.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

resource "aws_security_group" "rahul_private_sg" {
  name        = "rahul-private-sg"
  description = "Security group for private EC2"
  vpc_id      = aws_vpc.rahul.id

  tags = {
    Name = "rahul-private-security-group"
  }
}

resource "aws_vpc_security_group_ingress_rule" "private_ssh" {
  security_group_id            = aws_security_group.rahul_private_sg.id
  referenced_security_group_id = aws_security_group.rahul_public_sg.id
  from_port                    = 22
  to_port                      = 22
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "private_outbound" {
  security_group_id = aws_security_group.rahul_private_sg.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# Generate a new SSH private key

resource "tls_private_key" "my_key" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

# Create AWS EC2 key pair

resource "aws_key_pair" "terraform_key" {
  key_name   = "terraform-key"
  public_key = tls_private_key.my_key.public_key_openssh

  tags = {
    Name = "terraform-key"
  }
}

# Save private key locally

resource "local_sensitive_file" "private_key" {
  content         = tls_private_key.my_key.private_key_pem
  filename        = "${path.module}/terraform-key.pem"
  file_permission = "0400"
}

resource "aws_instance" "rahul_public_ec2" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = "t3.micro"
  subnet_id                   = aws_subnet.rahul_public_subnet.id
  vpc_security_group_ids      = [aws_security_group.rahul_public_sg.id]
  associate_public_ip_address = true
  key_name = aws_key_pair.terraform_key.key_name

  tags = {
    Name = "rahul-public-ec2"
  }
}

resource "aws_instance" "private_ec2" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = "t3.micro"
  subnet_id                   = aws_subnet.rahul_private_subnet.id
  vpc_security_group_ids      = [aws_security_group.rahul_private_sg.id]
  associate_public_ip_address = false
  key_name = aws_key_pair.terraform_key.key_name

  tags = {
    Name = "rahul-private-ec2"
  }
}