variable "aws_region" {
  description = "AWS region for the project"
  type        = string
  default     = "ap-south-1"
}

variable "admin_cidr" {
  description = "Trusted administrator public IPv4 CIDR"
  type        = string
}

variable "public_key_path" {
  description = "Path to the SSH public key on the Terraform server"
  type        = string
  default     = "/root/terraform-vpc-project/vpc.pub"
}