resource "aws_key_pair" "project" {
  key_name   = "project"
  public_key = file(pathexpand(var.public_key_path))
}
