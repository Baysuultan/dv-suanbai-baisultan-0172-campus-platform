output "server_public_ip" {
  description = "Elastic IP of the k3s server: app URL is http://<ip>/"
  value       = aws_eip.server.public_ip
}

output "server_instance_id" {
  description = "Use with: aws ssm start-session --target <id>"
  value       = aws_instance.server.id
}

output "agent_instance_id" {
  value = aws_instance.agent.id
}

output "agent_private_ip" {
  description = "Private-subnet node where MySQL runs (no public IP)"
  value       = aws_instance.agent.private_ip
}

output "ecr_repository_url" {
  value = aws_ecr_repository.app.repository_url
}

output "backup_bucket" {
  value = terraform_data.backups_bucket.output.bucket
}

output "secret_arns" {
  value = { for k, s in aws_secretsmanager_secret.this : k => s.arn }
}
