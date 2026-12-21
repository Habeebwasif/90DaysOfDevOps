data "aws_availability_zones" "available" {
  state = "available"
}

module "vpc" {
  # we need source 
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 5.0"

  name = "${var.cluster_name}-vpc"
  cidr = var.vpc_cidr

  azs             = ["us-west-1a", "us-west-1c"] # 2 availvility zones
  public_subnets  = ["10.0.1.0/24", "10.0.2.0/24"] # 2 public subnets
  private_subnets = ["10.0.11.0/24", "10.0.12.0/24"] # 2 private subnets
  enable_nat_gateway   = true
  single_nat_gateway   = true
  enable_dns_hostnames = true
  public_subnet_tags = {
    "kubernetes.io/role/elb" = 1
  }
  private_subnet_tags = {
    "kubernetes.io/role/internal-elb" = 1
  }

  tags = {
    Environment = "dev"
    Project     = "TerraWeek"
    ManagedBy   = "Terraform"
  }
}
