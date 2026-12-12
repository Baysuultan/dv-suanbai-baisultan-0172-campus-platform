data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical
  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
}

# Join token lives only in Terraform state (never committed) and user data.
resource "random_password" "k3s_token" {
  length  = 48
  special = false
}

resource "aws_eip" "server" {
  domain = "vpc"
  tags   = { Name = "${var.prefix}-server-eip" }
}

resource "aws_instance" "server" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.server_instance_type
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.server.id]
  iam_instance_profile   = var.instance_profile_name
  # No key pair: access through SSM Session Manager only.
  user_data = templatefile("${path.module}/userdata/server.sh.tftpl", {
    k3s_version = var.k3s_version
    token       = random_password.k3s_token.result
    public_ip   = aws_eip.server.public_ip
    node_name   = "${var.prefix}-server"
    namespace   = var.prefix
  })
  user_data_replace_on_change = true

  metadata_options {
    http_tokens                 = "required" # IMDSv2 only
    http_put_response_hop_limit = 2
  }
  root_block_device {
    volume_size = 30
    volume_type = "gp3"
    encrypted   = true
  }
  tags = { Name = "${var.prefix}-server", Role = "k3s-server" }
}

resource "aws_eip_association" "server" {
  instance_id   = aws_instance.server.id
  allocation_id = aws_eip.server.id
}

resource "aws_instance" "agent" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.agent_instance_type
  subnet_id              = aws_subnet.private.id
  vpc_security_group_ids = [aws_security_group.agent.id]
  iam_instance_profile   = var.instance_profile_name
  user_data = templatefile("${path.module}/userdata/agent.sh.tftpl", {
    k3s_version = var.k3s_version
    token       = random_password.k3s_token.result
    server_ip   = aws_instance.server.private_ip
    node_name   = "${var.prefix}-agent"
  })
  user_data_replace_on_change = true

  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }
  root_block_device {
    volume_size = 30
    volume_type = "gp3"
    encrypted   = true
  }
  tags       = { Name = "${var.prefix}-agent", Role = "k3s-agent" }
  depends_on = [aws_nat_gateway.main, aws_route_table_association.private]
}
