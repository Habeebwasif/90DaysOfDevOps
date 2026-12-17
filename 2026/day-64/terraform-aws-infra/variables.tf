variable "region" {
  description = "My AWS region to deploy into"
  type        = string
  default     = "us-west-1"
}

variable "vpc_cidr" {
  description = "CIDR block for VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "subnet_cidr" {
  description = "CIDR block for subnet"
  type        = string
  default     = "10.0.1.0/24"
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.micro" # using t3.micro - freetier
}

variable "project_name" {
  description = "Project name"
  type        = string
}

variable "environment" {
  description = "Deployment env" # i.e dev,stg,prod
  type        = string
  default     = "dev"
}

variable "allowed_ports" {
  description = "Inbound TCP ports alloed"
  type        = list(number)
  default     = [22, 80, 443]
}

variable "extra_tags" {
  description = "extra tags"
  type        = map(string) # values which'll be string
  default     = {}
}
