# locals block for dynamic values

locals {
  name_prefix = "${var.project_name}-${var.environment}"
  common_tags = {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}


# VPC - private networkk

resource "aws_vpc" "my_vpc" {

  cidr_block = var.vpc_cidr # "10.0.0.0/16"
  enable_dns_hostnames = true
  tags = merge(local.common_tags, var.extra_tags, {
    Name = "${local.name_prefix}-vpc"
  })
}

# Subnet under vpc

resource "aws_subnet" "my_subnet" {

  cidr_block              = var.subnet_cidr # "10.0.1.0/24"
  vpc_id                  = aws_vpc.my_vpc.id
  map_public_ip_on_launch = true
  availability_zone       = data.aws_availability_zones.available.names[0]
  tags = merge(local.common_tags, var.extra_tags, {
    Name = "${local.name_prefix}-subnet"
  })
}

# Internet gateway - For VPC

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.my_vpc.id

  tags = merge(local.common_tags, var.extra_tags, {
    Name = "${local.name_prefix}-igw"
  })
}

# Route table - routes traffic from subnet to IGW

resource "aws_route_table" "rt" {
  vpc_id = aws_vpc.my_vpc.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }
  tags = merge(local.common_tags, var.extra_tags, {
    Name = "${local.name_prefix}-rt"
  })
}

# route tablee association to subnet

resource "aws_route_table_association" "rt-association" {

  subnet_id      = aws_subnet.my_subnet.id
  route_table_id = aws_route_table.rt.id

}

# AWS security grp to allow traffic

resource "aws_security_group" "my_sg" {
  vpc_id = aws_vpc.my_vpc.id

  dynamic "ingress" {
    for_each = var.allowed_ports
    content {
      description = "Allow portt ${ingress.value}"
      cidr_blocks = ["0.0.0.0/0"]
      from_port   = ingress.value
      protocol    = "tcp"
      to_port     = ingress.value
    }
  }

  egress {
    description = "Allow all outbound"
    cidr_blocks = ["0.0.0.0/0"]
    from_port   = 0
    protocol    = "-1" # -1 is used for all protocolss
    to_port     = 0
  }
  tags = merge(local.common_tags, var.extra_tags, {
    Name = "${local.name_prefix}-sg"
  })
}

# SSH key-pair gen

resource "aws_key_pair" "my_key_pair" {

  key_name   = "${local.name_prefix}-key" # "terra-key"
  public_key = file("~/.ssh/terra-key.pub")

}

# DATA SOURCE WHICH FETCHES LATEST AMI

data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-gp2"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  filter {
    name   = "root-device-type"
    values = ["ebs"]
  }

  filter {
    name   = "block-device-mapping.volume-type"
    values = ["gp2"] # gp2 root volume
  }
}

# Availability zones that are currently available in this region

data "aws_availability_zones" "available" {
  state = "available"
}

# Creating EC2 instance 

resource "aws_instance" "my-ec2" {
  ami                         = data.aws_ami.amazon_linux.id # "ami-00fec33ea4d5a5b0b" # ami replace "ami-0f5960456b81f5f88"
  instance_type               = var.environment == "prod" ? "t3.small" : "t3.micro" #var.instance_type # "t3.micro"
  key_name                    = aws_key_pair.my_key_pair.key_name
  subnet_id                   = aws_subnet.my_subnet.id
  vpc_security_group_ids      = [aws_security_group.my_sg.id]
  associate_public_ip_address = true
  tags = merge(local.common_tags, var.extra_tags, {
    Name = "${local.name_prefix}-server"
    # LockTest = "true" # lock demo
  })
}

# Explicitly adding S3 bucket for dependecy

resource "aws_s3_bucket" "s3-bucket" {

  bucket     = lower("${local.name_prefix}-bucket")
  depends_on = [aws_instance.my-ec2]
  tags = merge(local.common_tags, var.extra_tags, {

    Name = "${local.name_prefix}-bucket"

  })
}

# manual bucket import

resource "aws_s3_bucket" "logs_bucket" {
  bucket = "terraweek-import-test-manualbucket"

}
