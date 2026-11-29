# Web server security group
resource "aws_security_group" "web" {
  name        = "${var.project_name}-web-sg"
  description = "Security group for TravelMemory web server"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "${var.project_name}-web-sg"
  }
}

# Database server security group
resource "aws_security_group" "database" {
  name        = "${var.project_name}-database-sg"
  description = "Security group for MongoDB server"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "${var.project_name}-database-sg"
  }
}

# Allow SSH only from trusted public IP
resource "aws_vpc_security_group_ingress_rule" "web_ssh" {
  security_group_id = aws_security_group.web.id
  description       = "SSH from trusted IP"

  cidr_ipv4   = var.allowed_ssh_cidr
  from_port   = 22
  to_port     = 22
  ip_protocol = "tcp"
}

# Allow HTTP access from internet
resource "aws_vpc_security_group_ingress_rule" "web_http" {
  security_group_id = aws_security_group.web.id
  description       = "Public HTTP access"

  cidr_ipv4   = "0.0.0.0/0"
  from_port   = 80
  to_port     = 80
  ip_protocol = "tcp"
}

# Allow SSH through web server jump host
resource "aws_vpc_security_group_ingress_rule" "database_ssh" {
  security_group_id = aws_security_group.database.id
  description       = "SSH from web security group"

  referenced_security_group_id = aws_security_group.web.id

  from_port   = 22
  to_port     = 22
  ip_protocol = "tcp"
}

# Allow MongoDB access from web server
resource "aws_vpc_security_group_ingress_rule" "database_mongodb" {
  security_group_id = aws_security_group.database.id
  description       = "MongoDB access from web server"

  referenced_security_group_id = aws_security_group.web.id

  from_port   = 27017
  to_port     = 27017
  ip_protocol = "tcp"
}

# Web server outbound traffic
resource "aws_vpc_security_group_egress_rule" "web_outbound" {
  security_group_id = aws_security_group.web.id
  description       = "Allow outbound IPv4 traffic"

  cidr_ipv4   = "0.0.0.0/0"
  ip_protocol = "-1"
}

# Database server outbound traffic
resource "aws_vpc_security_group_egress_rule" "database_outbound" {
  security_group_id = aws_security_group.database.id
  description       = "Allow outbound IPv4 traffic"

  cidr_ipv4   = "0.0.0.0/0"
  ip_protocol = "-1"
}

