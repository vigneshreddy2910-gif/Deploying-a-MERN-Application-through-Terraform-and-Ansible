variable "aws_region" {
  description = "AWS region for infrastructure deployment"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Name of the project"
  type        = string
  default     = "travelmemory"
}

variable "vpc_cidr" {
  description = "CIDR block for TravelMemory VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidr" {
  description = "CIDR block for the public subnet"
  type        = string
  default     = "10.0.1.0/24"
}

variable "private_subnet_cidr" {
  description = "CIDR block for the private subnet"
  type        = string
  default     = "10.0.2.0/24"
}

variable "allowed_ssh_cidr" {
  description = "Trusted public IPv4 address allowed to access SSH"
  type        = string

  validation {
    condition = (
      can(cidrnetmask(var.allowed_ssh_cidr)) &&
      endswith(var.allowed_ssh_cidr, "/32")
    )
    error_message = "Provide a valid IPv4 CIDR ending in /32."
  }
}

variable "web_instance_type" {
  description = "EC2 instance type for the web server"
  type        = string
  default     = "t3.medium"
}

variable "database_instance_type" {
  description = "EC2 instance type for the database server"
  type        = string
  default     = "t3.small"
}

variable "root_volume_size" {
  description = "Root EBS volume size in GiB"
  type        = number
  default     = 20
}

variable "ssh_public_key_path" {
  description = "Path to the SSH public key"
  type        = string
  default     = "keys/travelmemory.pub"
}