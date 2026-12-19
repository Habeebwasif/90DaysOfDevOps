variable "ami_id" {
  description = "AMI ID"
  type        = string
}

variable "instance_type" {
  description = "ec2 instance type"
  type        = string
  default     = "t3.micro"
}

variable "subnet_id" {
  description = "subnet id"
  type        = string
}

variable "security_group_ids" {
  description = "security group ids"
  type        = list(string)
}

variable "instance_name" {
  description = "valeu of Name tag"
  type        = string
}

variable "tags" {
  description = "extra tags to merge with the name tag"
  type        = map(string)
  default     = {}
}
