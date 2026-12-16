output "instance_id" {
  description = "ID of the subnet router instance"
  value       = aws_instance.this.id
}

output "security_group_id" {
  description = "ID of the subnet router security group"
  value       = aws_security_group.this.id
}