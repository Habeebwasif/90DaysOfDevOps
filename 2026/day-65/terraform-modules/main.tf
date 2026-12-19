# # VPC - private networkk
#resource "aws_vpc" "my_vpc" {
#  cidr_block = "10.0.0.0/16"
#  tags = {
#    Name = "TerraWeek-VPC"
#  }
#}
# Subnet under vpc
#resource "aws_subnet" "my_subnet" {
#  cidr_block              = "10.0.1.0/24"
#  vpc_id                  = aws_vpc.my_vpc.id
#  map_public_ip_on_launch = true
#  tags = {
#    Name = "TerraWeek-Public-Subnet"
#  }
#}
## Internet gateway - For VPC
#resource "aws_internet_gateway" "igw" {
#  vpc_id = aws_vpc.my_vpc.id
#  tags = {
#    Name = "TerraWeek-IGW"
#  }
#}
## Route table - routes traffic from subnet to IGW
#resource "aws_route_table" "rt" {
# vpc_id = aws_vpc.my_vpc.id
#  route {
#    cidr_block = "0.0.0.0/0"
#    gateway_id = aws_internet_gateway.igw.id
#  }
#  tags = {
#    Name = "TerraWeek-RouteTable"
#   }
# }
# # route tablee association to subnet
#resource "aws_route_table_association" "rt-association" {
#  subnet_id      = aws_subnet.my_subnet.id
#  route_table_id = aws_route_table.rt.id
#}

locals {
  common_tags = {
    Project = "TerraWeek"
  }
}

data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-*-x86_64"]
  }
}


# ---- public registry vpc module ---


data "aws_availability_zones" "available" {
  state = "available"
}

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "5.21.0" # pinning exact version

  name = "terraweek-vpc"
  cidr = "10.0.0.0/16"

  azs             = slice(data.aws_availability_zones.available.names, 0, 2)
  public_subnets  = ["10.0.1.0/24", "10.0.2.0/24"]
  private_subnets = ["10.0.3.0/24", "10.0.4.0/24"]

  enable_nat_gateway   = false
  enable_dns_hostnames = true

  tags = local.common_tags
}


# ---these are custom moduless ---

module "web_sg" {
  source        = "./modules/security-group"
  vpc_id        = module.vpc.vpc_id
  sg_name       = "terraweek-web-sg"
  ingress_ports = [22, 80, 443]
  tags          = local.common_tags
}

module "web_server" {
  source             = "./modules/ec2-instance"
  ami_id             = data.aws_ami.amazon_linux.id
  instance_type      = "t3.micro"
  subnet_id          = module.vpc.public_subnets[0]
  security_group_ids = [module.web_sg.sg_id]
  instance_name      = "terraweek-web"
  tags               = local.common_tags
}

module "api_server" {
  source             = "./modules/ec2-instance"
  ami_id             = data.aws_ami.amazon_linux.id
  instance_type      = "t3.micro"
  subnet_id          = module.vpc.public_subnets[0]
  security_group_ids = [module.web_sg.sg_id]
  instance_name      = "terraweek-api"
  tags               = local.common_tags
}

# AWS security grp to allow traffic
# resource "aws_security_group" "my_sg" {
#   vpc_id = aws_vpc.my_vpc.id
#   ingress {
#     description = "Allow ssh"
#     cidr_blocks = ["0.0.0.0/0"]
#     from_port   = 22
#     protocol    = "tcp"
#     to_port     = 22
#   }
#   ingress {
#     description = "Allow HTTP"
#     cidr_blocks = ["0.0.0.0/0"]
#     from_port   = 80
#     protocol    = "tcp"
#     to_port     = 80
#   }
#   egress {
#     description = "Allow all outbound"
#     cidr_blocks = ["0.0.0.0/0"]
#     from_port   = 0
#     protocol    = "-1" # -1 is used for all protocolss
#     to_port     = 0
#   }
#   tags = {
#     Name = "TerraWeek-SG"
#   }
# }

# SSH key-pair gen
# resource "aws_key_pair" "my_key_pair" {
#   key_name   = "terra-key"
#   public_key = file("~/.ssh/terra-key.pub")
# }

# Creating EC2 instance 
# resource "aws_instance" "my-ec2" {
#   ami                         = "ami-00fec33ea4d5a5b0b" # ami replace "ami-0f5960456b81f5f88"
#   instance_type               = "t3.micro"
#   key_name                    = aws_key_pair.my_key_pair.key_name
#   subnet_id                   = aws_subnet.my_subnet.id
#   vpc_security_group_ids      = [aws_security_group.my_sg.id]
#   associate_public_ip_address = true
#   lifecycle {
#     create_before_destroy = true
#   }
#   tags = {
#     Name = "TerraWeek-Server"
#   }
# }

# Explicitly adding S3 bucket for dependecy
# resource "aws_s3_bucket" "s3-bucket" {
#   bucket     = "terraweek-ec2"
#   depends_on = [aws_instance.my-ec2]
#   tags = {
#     Name = "TerraWeek-S3-Bucket"
#   }
# }
