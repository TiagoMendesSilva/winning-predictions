output "api_public_ip" {
  description = "Elastic IP of the API instance"
  value       = aws_eip.api.public_ip
}

output "api_instance_id" {
  description = "EC2 instance ID"
  value       = aws_instance.api.id
}

output "api_health_url" {
  description = "Health check URL"
  value       = var.domain_name != "" ? "https://${var.domain_name}/verify/health" : "http://${aws_eip.api.public_ip}/verify/health"
}

output "rds_endpoint" {
  description = "RDS endpoint"
  value       = aws_db_instance.main.endpoint
}

output "rds_address" {
  description = "RDS hostname"
  value       = aws_db_instance.main.address
}

output "db_name" {
  description = "Database name"
  value       = aws_db_instance.main.db_name
}

output "db_username" {
  description = "Database username"
  value       = aws_db_instance.main.username
}

output "db_password" {
  description = "Database password (sensitive)"
  value       = var.db_password
  sensitive   = true
}

output "ssh_command" {
  description = "SSH command when key_name is provided, otherwise SSM hint"
  value       = var.key_name != null ? "ssh -i <sua-chave.pem> ubuntu@${aws_eip.api.public_ip}" : "aws ssm start-session --target ${aws_instance.api.id}"
}
