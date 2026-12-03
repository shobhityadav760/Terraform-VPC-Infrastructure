 tags = {
    Name = "public-rt"
  }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat.id
  }

  tags = {
    Name = "private-rt"
  }
}

resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}

[root@terraform-server terraform-vpc-project]# ls
aws.tf  compute.tf  credentials.tf  keypair.tf  output.tf  security.tf  terraform.tfstate  terraform.tfstate.backup  terraform.tfvars  variable.tf  version.tf  vpc  vpc.pub
[root@terraform-server terraform-vpc-project]# cat credentials.tf 
provider "aws" {
  region     = "ap-south-1"
  access_key = "AKIA2GQW6ORCQJJV5HJP"
  secret_key = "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"
}
[root@terraform-server terraform-vpc-project]# cat keypair.tf 
resource "aws_key_pair" "project" {
  key_name   = "project"
  public_key = file(pathexpand(var.public_key_path))
}
[root@terraform-server terraform-vpc-project]# vim compute.tf 
[root@terraform-server terraform-vpc-project]# cat output.tf 
output "vpc_id" {
  description = "ID of the project VPC"
  value       = aws_vpc.main.id
}

output "public_ip" {
  description = "Public IPv4 address of the web server"
  value       = aws_instance.pub.public_ip
}

output "private_ip" {
  description = "Private IPv4 address of the database server"
  value       = aws_instance.pvt.private_ip
}

output "website_url" {
  description = "URL of the Apache website"
  value       = "http://${aws_instance.pub.public_ip}"
}