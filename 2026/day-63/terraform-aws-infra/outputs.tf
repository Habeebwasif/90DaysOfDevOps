output "vpc_id" {
  description = "VPC id"
  value       = aws_vpc.my_vpc.id
}

output "subnet_id" {
  description = "Subent id"
  value       = aws_subnet.my_subnet.id
}

output "instance_id" {
  description = "EC2 instance id"
  value       = aws_instance.my-ec2.id
}

output "instance_public_ip" {
  description = "EC2 instance public ip"
  value       = aws_instance.my-ec2.public_ip
}

output "instance_public_dns" {
  description = "EC2 instance public dns"
  value       = aws_instance.my-ec2.public_dns
}

output "security_group_id" {
  description = "security group id"
  value       = aws_security_group.my_sg.id
}
