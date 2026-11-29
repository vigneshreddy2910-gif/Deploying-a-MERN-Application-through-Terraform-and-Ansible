# Create separate IAM roles for web and database servers
resource "aws_iam_role" "ec2" {
  for_each = toset(["web", "database"])

  name = "${var.project_name}-${each.key}-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = {
    Name = "${var.project_name}-${each.key}-role"
  }
}

# Attach Systems Manager permissions
resource "aws_iam_role_policy_attachment" "ssm" {
  for_each = aws_iam_role.ec2

  role       = each.value.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# IAM instance profiles for EC2
resource "aws_iam_instance_profile" "ec2" {
  for_each = aws_iam_role.ec2

  name = "${var.project_name}-${each.key}-profile"
  role = each.value.name
}