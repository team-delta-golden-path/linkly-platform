output "vpc_id" {
  description = "ID of the VPC."
  value       = aws_vpc.main.id
}

output "public_subnet_ids" {
  description = "IDs of the public subnets."
  value       = local.public_subnet_ids
}

output "private_subnet_ids" {
  description = "IDs of the private subnets."
  value       = local.private_subnet_ids
}

output "nlb_security_group_id" {
  description = "ID of the Network Load Balancer security group."
  value       = aws_security_group.nlb.id
}

output "eks_nodes_security_group_id" {
  description = "ID of the EKS worker node security group."
  value       = aws_security_group.eks_nodes.id
}

output "tailscale_router_security_group_id" {
  description = "ID of the Tailscale subnet router security group."
  value       = aws_security_group.tailscale_router.id
}