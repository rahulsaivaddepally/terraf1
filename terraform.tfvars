aws_region = "ca-west-1"

project_name = "rahul"

vpc_cidr = "10.0.0.0/16"

subnet_cidrs = {
  public  = "10.0.1.0/24"
  private = "10.0.2.0/24"
}

availability_zone = "ca-west-1a"

instance_types = {
  public  = "t3.micro"
  private = "t3.micro"
}

admin_ip_cidr = "YOUR_PUBLIC_IP/32"

key_pair_name = "terraform-key"
