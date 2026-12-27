# Latest Amazon Linux 2023 image
data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

# No inbound rules; outbound only (uses the default VPC)
resource "aws_security_group" "ec2" {
  name        = "log-archive-sg"
  description = "Outbound only"

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_instance" "logs" {
  ami                         = data.aws_ssm_parameter.al2023.value
  instance_type               = "t3.micro"
  iam_instance_profile        = aws_iam_instance_profile.ec2.name
  vpc_security_group_ids      = [aws_security_group.ec2.id]
  associate_public_ip_address = true

  tags = { Name = "log-archive-server" }

  lifecycle {
    ignore_changes = [ami] # don't replace the server when a new image is released
  }
}

output "instance_id" {
  value = aws_instance.logs.id
}
