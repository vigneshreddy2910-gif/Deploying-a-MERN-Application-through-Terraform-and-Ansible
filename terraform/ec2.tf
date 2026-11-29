# Retrieve official Ubuntu 24.04 LTS AMI
data "aws_ssm_parameter" "ubuntu" {
  name = "/aws/service/canonical/ubuntu/server/noble/stable/current/amd64/hvm/ebs-gp3/ami-id"
}

# Import SSH public key into AWS
resource "aws_key_pair" "travelmemory" {
  key_name   = "${var.project_name}-key"
  public_key = trimspace(file("${path.module}/${var.ssh_public_key_path}"))

  tags = {
    Name = "${var.project_name}-key"
  }
}

# Public EC2 - Web server
resource "aws_instance" "web" {
  ami           = nonsensitive(data.aws_ssm_parameter.ubuntu.value)
  instance_type = var.web_instance_type

  subnet_id                   = aws_subnet.public.id
  associate_public_ip_address = true

  vpc_security_group_ids = [
    aws_security_group.web.id
  ]

  key_name = aws_key_pair.travelmemory.key_name

  iam_instance_profile = aws_iam_instance_profile.ec2["web"].name

  root_block_device {
    volume_type           = "gp3"
    volume_size           = var.root_volume_size
    encrypted             = true
    delete_on_termination = true
  }

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  credit_specification {
    cpu_credits = "standard"
  }

  depends_on = [
    aws_route_table_association.public,
    aws_iam_role_policy_attachment.ssm
  ]

  tags = {
    Name = "${var.project_name}-web"
    Role = "Web"
  }
}

# Private EC2 - MongoDB database server
resource "aws_instance" "database" {
  ami           = nonsensitive(data.aws_ssm_parameter.ubuntu.value)
  instance_type = var.database_instance_type

  subnet_id                   = aws_subnet.private.id
  associate_public_ip_address = false

  vpc_security_group_ids = [
    aws_security_group.database.id
  ]

  key_name = aws_key_pair.travelmemory.key_name

  iam_instance_profile = aws_iam_instance_profile.ec2["database"].name

  root_block_device {
    volume_type           = "gp3"
    volume_size           = var.root_volume_size
    encrypted             = true
    delete_on_termination = true
  }

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  credit_specification {
    cpu_credits = "standard"
  }

  depends_on = [
    aws_route_table_association.private,
    aws_iam_role_policy_attachment.ssm
  ]

  tags = {
    Name = "${var.project_name}-database"
    Role = "Database"
  }
}