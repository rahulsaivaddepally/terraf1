# ==========================================
# 1. TERRAFORM AND PROVIDERS
# ==========================================

terraform {
  required_version = ">= 1.5.0"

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
  backend "s3" {
    bucket       = "rahul-bucket-terraform-12345"
    key          = "rahul-project/terraform.tfstate"
    region       = "ca-west-1"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = var.aws_region
}

# ==========================================
# 2. VPC
# ==========================================

resource "aws_vpc" "rahul" {
  cidr_block           = var.vpc_cidr
  instance_tenancy     = "default"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${var.project_name}-vpc"
  }
}

# ==========================================
# 3. PUBLIC SUBNET
# ==========================================

resource "aws_subnet" "rahul_public_subnet" {
  vpc_id                  = aws_vpc.rahul.id
  cidr_block              = var.subnet_cidrs["public"]
  availability_zone       = var.availability_zone
  map_public_ip_on_launch = true

  tags = {
    Name = "${var.project_name}-public-subnet"
  }
}

# ==========================================
# 4. PRIVATE SUBNET
# ==========================================

resource "aws_subnet" "rahul_private_subnet" {
  vpc_id                  = aws_vpc.rahul.id
  cidr_block              = var.subnet_cidrs["private"]
  availability_zone       = var.availability_zone
  map_public_ip_on_launch = false

  tags = {
    Name = "${var.project_name}-private-subnet"
  }
}

# ==========================================
# 5. INTERNET GATEWAY
# ==========================================

resource "aws_internet_gateway" "rahul_igw" {
  vpc_id = aws_vpc.rahul.id

  tags = {
    Name = "${var.project_name}-igw"
  }
}

# ==========================================
# 6. PUBLIC ROUTE TABLE
# ==========================================

resource "aws_route_table" "rahul_public_rt" {
  vpc_id = aws_vpc.rahul.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.rahul_igw.id
  }

  tags = {
    Name = "${var.project_name}-public-rt"
  }
}

# Associate public subnet with public route table

resource "aws_route_table_association" "public_assoc" {
  subnet_id      = aws_subnet.rahul_public_subnet.id
  route_table_id = aws_route_table.rahul_public_rt.id
}

# ==========================================
# 7. ELASTIC IP FOR NAT
# ==========================================

resource "aws_eip" "nat_eip" {
  domain = "vpc"

  tags = {
    Name = "${var.project_name}-nat-eip"
  }
}

# ==========================================
# 8. NAT GATEWAY
# ==========================================

resource "aws_nat_gateway" "my_nat" {
  allocation_id = aws_eip.nat_eip.id
  subnet_id     = aws_subnet.rahul_public_subnet.id

  depends_on = [
    aws_internet_gateway.rahul_igw,
    aws_route_table_association.public_assoc
  ]

  tags = {
    Name = "${var.project_name}-nat-gateway"
  }
}

# ==========================================
# 9. PRIVATE ROUTE TABLE
# ==========================================

resource "aws_route_table" "private_rt" {
  vpc_id = aws_vpc.rahul.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.my_nat.id
  }

  tags = {
    Name = "${var.project_name}-private-rt"
  }
}

# Associate private subnet with private route table

resource "aws_route_table_association" "private_assoc" {
  subnet_id      = aws_subnet.rahul_private_subnet.id
  route_table_id = aws_route_table.private_rt.id
}

# ==========================================
# 10. PUBLIC SECURITY GROUP
# ==========================================

resource "aws_security_group" "rahul_public_sg" {
  name        = "${var.project_name}-public-sg"
  description = "Security group for public EC2"
  vpc_id      = aws_vpc.rahul.id

  tags = {
    Name = "${var.project_name}-public-sg"
  }
}

# Allow SSH only from your approved public IP

resource "aws_vpc_security_group_ingress_rule" "public_ssh" {
  security_group_id = aws_security_group.rahul_public_sg.id
  cidr_ipv4         = var.admin_ip_cidr
  from_port         = 22
  to_port           = 22
  ip_protocol       = "tcp"
}

# Allow all outbound IPv4 traffic

resource "aws_vpc_security_group_egress_rule" "public_outbound" {
  security_group_id = aws_security_group.rahul_public_sg.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# ==========================================
# 11. PRIVATE SECURITY GROUP
# ==========================================

resource "aws_security_group" "rahul_private_sg" {
  name        = "${var.project_name}-private-sg"
  description = "Security group for private EC2"
  vpc_id      = aws_vpc.rahul.id

  tags = {
    Name = "${var.project_name}-private-sg"
  }
}

# Allow SSH from instances using public SG

resource "aws_vpc_security_group_ingress_rule" "private_ssh" {
  security_group_id            = aws_security_group.rahul_private_sg.id
  referenced_security_group_id = aws_security_group.rahul_public_sg.id
  from_port                    = 22
  to_port                      = 22
  ip_protocol                  = "tcp"
}

# Allow outbound IPv4 traffic

resource "aws_vpc_security_group_egress_rule" "private_outbound" {
  security_group_id = aws_security_group.rahul_private_sg.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# ==========================================
# 12. UBUNTU AMI
# ==========================================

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

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
}

# ==========================================
# 13. GENERATE SSH KEY PAIR
# ==========================================

resource "tls_private_key" "my_key" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "aws_key_pair" "terraform_key" {
  key_name   = var.key_pair_name
  public_key = tls_private_key.my_key.public_key_openssh

  tags = {
    Name = var.key_pair_name
  }
}

# Save private key on Terraform machine

resource "local_sensitive_file" "private_key" {
  content         = tls_private_key.my_key.private_key_pem
  filename        = "${path.module}/${var.key_pair_name}.pem"
  file_permission = "0400"
}

# ==========================================
# 14. PUBLIC EC2 INSTANCE
# ==========================================

resource "aws_instance" "rahul_public_ec2" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = var.instance_types["public"]
  subnet_id                   = aws_subnet.rahul_public_subnet.id
  vpc_security_group_ids      = [aws_security_group.rahul_public_sg.id]
  associate_public_ip_address = true
  key_name                    = aws_key_pair.terraform_key.key_name

  tags = {
    Name = "${var.project_name}-public-ec2"
  }
}

# ==========================================
# 15. PRIVATE EC2 INSTANCE
# ==========================================

resource "aws_instance" "private_ec2" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = var.instance_types["private"]
  subnet_id                   = aws_subnet.rahul_private_subnet.id
  vpc_security_group_ids      = [aws_security_group.rahul_private_sg.id]
  associate_public_ip_address = false
  key_name                    = aws_key_pair.terraform_key.key_name

  tags = {
    Name = "${var.project_name}-private-ec2"
  }
}
