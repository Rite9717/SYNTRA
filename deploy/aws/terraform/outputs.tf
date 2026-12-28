output "public_ip" {
  description = "Elastic IP address of the Syntra EC2 instance"
  value       = aws_eip.syntra.public_ip
}

output "app_url" {
  description = "Syntra web URL"
  value       = "http://${aws_eip.syntra.public_ip}"
}

output "ssh_command" {
  description = "SSH command to connect to the instance"
  value       = "ssh -i /path/to/${var.key_pair_name}.pem ubuntu@${aws_eip.syntra.public_ip}"
}

output "grafana_tunnel_command" {
  description = "SSH tunnel command to access Grafana (localhost:3001) and Prometheus (localhost:9090)"
  value       = "ssh -i /path/to/${var.key_pair_name}.pem -N -L 3001:localhost:3001 -L 9090:localhost:9090 ubuntu@${aws_eip.syntra.public_ip}"
}
