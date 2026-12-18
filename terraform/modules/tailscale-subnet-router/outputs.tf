output "instance_id" {
  description = "ID of the subnet router instance"
  value       = aws_instance.this.id
}