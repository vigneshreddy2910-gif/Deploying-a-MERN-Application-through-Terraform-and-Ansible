output "vpc_id" {
  description = "ID of the TravelMemory VPC"
  value       = aws_vpc.main.id
}

output "public_subnet_id" {
  description = "ID of the public subnet"
  value       = aws_subnet.public.id
}

output "private_subnet_id" {
  description = "ID of the private subnet"
  value       = aws_subnet.private.id
}

output "availability_zone" {
  description = "Availability Zone used for deployment"
  value       = aws_subnet.public.availability_zone
}

output "internet_gateway_id" {
  description = "Internet Gateway ID"
  value       = aws_internet_gateway.main.id
}

output "nat_gateway_id" {
  description = "NAT Gateway ID"
  value       = aws_nat_gateway.main.id
}

output "nat_gateway_public_ip" {
  description = "Public Elastic IP of the NAT Gateway"
  value       = aws_eip.nat.public_ip
}

output "public_route_table_id" {
  description = "Public route table ID"
  value       = aws_route_table.public.id
}

output "private_route_table_id" {
  description = "Private route table ID"
  value       = aws_route_table.private.id
}

output "web_security_group_id" {
  description = "Web server security group ID"
  value       = aws_security_group.web.id
}

output "database_security_group_id" {
  description = "Database server security group ID"
  value       = aws_security_group.database.id
}

output "web_iam_role_name" {
  description = "IAM role for web server"
  value       = aws_iam_role.ec2["web"].name
}

output "database_iam_role_name" {
  description = "IAM role for database server"
  value       = aws_iam_role.ec2["database"].name
}

output "web_instance_id" {
  description = "Web server EC2 instance ID"
  value       = aws_instance.web.id
}

output "web_public_ip" {
  description = "Public IP of the web server"
  value       = aws_instance.web.public_ip
}

output "web_private_ip" {
  description = "Private IP of the web server"
  value       = aws_instance.web.private_ip
}

output "database_instance_id" {
  description = "Database server EC2 instance ID"
  value       = aws_instance.database.id
}

output "database_private_ip" {
  description = "Private IP of MongoDB server"
  value       = aws_instance.database.private_ip
}

output "application_url" {
  description = "Planned public URL of TravelMemory"
  value       = "http://${aws_instance.web.public_ip}"
}