resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(var.vpc_tags, {
    Name = "${var.environment}-vpc"
  })
}

resource "aws_default_security_group" "main_sg" {
  vpc_id = aws_vpc.main.id

  ingress = []
  egress  = []

  tags = merge(var.vpc_tags, {
    Name = "default-sg-deny-all"
  })
}

resource "aws_subnet" "public" {
  for_each = local.public_subnets

  vpc_id                  = aws_vpc.main.id
  availability_zone       = each.key
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, each.value)
  map_public_ip_on_launch = false

  tags = merge(var.vpc_tags, {
    Name                     = "${var.environment}-public-${each.value + 1}"
    "kubernetes.io/role/elb" = "1" # within our service.yaml we can reference our nlb in our public subnet using "service.beta.kubernetes.io/aws-load-balancer-scheme: internet-facing" rather than hardcoding subnet ids
  })
}

resource "aws_subnet" "private" {
  for_each = local.private_subnets # 2 subnets across 2 azs a requirement for eks auto mode but we will only schedule on one in devv using node pools

  vpc_id                  = aws_vpc.main.id
  availability_zone       = each.key
  cidr_block              = cidrsubnet(var.vpc_cidr, 4, each.value + 1)
  map_public_ip_on_launch = false

  tags = merge(var.vpc_tags, {
    Name = "${var.environment}-private-${each.value + 1}"
  })
}

resource "aws_eip" "nat" {
  domain = "vpc"

  tags = merge(var.vpc_tags, {
    Name = "${var.environment}-nat-eip"
  })
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(var.vpc_tags, {
    Name = "${var.environment}-igw"
  })
}

#### NAT

resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public[data.aws_availability_zones.available.names[0]].id

  depends_on = [aws_internet_gateway.main]

  tags = merge(var.vpc_tags, {
    Name = "${var.environment}-nat"
  })
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  tags = merge(var.vpc_tags, {
    Name = "${var.environment}-public-route-table"
  })
}

resource "aws_route" "public_internet" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.main.id
}

resource "aws_route_table_association" "public" {
  for_each = aws_subnet.public

  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  tags = merge(var.vpc_tags, {
    Name = "${var.environment}-private-route-table"
  })
}

resource "aws_route" "private_nat" {
  route_table_id         = aws_route_table.private.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.main.id
}

resource "aws_route_table_association" "private" {
  for_each = aws_subnet.private

  subnet_id      = each.value.id
  route_table_id = aws_route_table.private.id
}

resource "aws_vpc_endpoint" "s3" {
  vpc_id            = aws_vpc.main.id
  service_name      = "com.amazonaws.${data.aws_region.current.region}.s3"
  vpc_endpoint_type = "Gateway"

  route_table_ids = [aws_route_table.private.id]

  tags = merge(var.vpc_tags, {
    Name = "${var.environment}-s3-endpoint"
  })
}

# Security Groups

resource "aws_security_group" "nlb" {
  name        = "${var.nlb_sg_name}-${var.environment}"
  description = "Security group for the Network Load Balancer"
  vpc_id      = aws_vpc.main.id

  tags = merge(var.vpc_tags, {
    Name = "${var.nlb_sg_name}-${var.environment}"
  })
}

resource "aws_vpc_security_group_ingress_rule" "nlb_http" {
  description       = "Allow HTTP traffic, will be redirected to HTTPS"
  security_group_id = aws_security_group.nlb.id
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
  cidr_ipv4         = "0.0.0.0/0"

  tags = var.vpc_tags
}

resource "aws_vpc_security_group_ingress_rule" "nlb_https" {
  description       = "Allow inbound HTTPS traffic"
  security_group_id = aws_security_group.nlb.id
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
  cidr_ipv4         = "0.0.0.0/0"

  tags = var.vpc_tags
}

resource "aws_vpc_security_group_egress_rule" "nlb_to_traefik_http" {
  description                  = "Allow outbound traffic to Traefik HTTP entrypoint"
  security_group_id            = aws_security_group.nlb.id
  referenced_security_group_id = var.cluster_security_group_id
  from_port                    = 8000
  to_port                      = 8000
  ip_protocol                  = "tcp"

  tags = var.vpc_tags
}

resource "aws_vpc_security_group_egress_rule" "nlb_to_traefik_https" {
  description                  = "Allow outbound traffic to Traefik HTTPS entrypoint"
  security_group_id            = aws_security_group.nlb.id
  referenced_security_group_id = var.cluster_security_group_id
  from_port                    = 8443
  to_port                      = 8443
  ip_protocol                  = "tcp"

  tags = var.vpc_tags
}

resource "aws_vpc_security_group_ingress_rule" "cluster_from_nlb_http" {
  description                  = "Allow NLB traffic to Traefik HTTP entrypoint"
  security_group_id            = var.cluster_security_group_id
  referenced_security_group_id = aws_security_group.nlb.id
  from_port                    = 8000
  to_port                      = 8000
  ip_protocol                  = "tcp"

  tags = var.vpc_tags
}

resource "aws_vpc_security_group_ingress_rule" "cluster_from_nlb_https" {
  description                  = "Allow NLB traffic to Traefik HTTPS entrypoint"
  security_group_id            = var.cluster_security_group_id
  referenced_security_group_id = aws_security_group.nlb.id
  from_port                    = 8443
  to_port                      = 8443
  ip_protocol                  = "tcp"

  tags = var.vpc_tags
}

resource "aws_security_group" "eks_nodes" {
  name        = "${var.eks_nodes_sg_name}-${var.environment}"
  description = "Security group for EKS worker nodes"
  vpc_id      = aws_vpc.main.id

  tags = merge(var.vpc_tags, {
    Name = "${var.eks_nodes_sg_name}-${var.environment}"
  })
}

resource "aws_vpc_security_group_ingress_rule" "node_to_node" {
  for_each = local.node_to_node_ports

  description                  = "Node SG inbound: allow TCP ${each.value} from node SG (${each.key})"
  security_group_id            = aws_security_group.eks_nodes.id
  referenced_security_group_id = aws_security_group.eks_nodes.id
  ip_protocol                  = "tcp"
  from_port                    = each.value
  to_port                      = each.value

  tags = var.vpc_tags
}

resource "aws_vpc_security_group_egress_rule" "nodes_outbound_https" {
  description       = "Allow HTTPS outbound traffic from EKS nodes"
  security_group_id = aws_security_group.eks_nodes.id
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  #trivy:ignore:AWS-0104 
  cidr_ipv4 = "0.0.0.0/0" #Required to be open to the internet for access to github for gitops

  tags = var.vpc_tags
}

resource "aws_vpc_security_group_egress_rule" "nodes_outbound_self" {
  description                  = "Allow communication between EKS nodes"
  security_group_id            = aws_security_group.eks_nodes.id
  referenced_security_group_id = aws_security_group.eks_nodes.id
  ip_protocol                  = "-1"

  tags = var.vpc_tags
}

resource "aws_vpc_security_group_ingress_rule" "nodes_from_nlb_http" {
  description                  = "Allow NLB traffic to Traefik HTTP entrypoint"
  security_group_id            = aws_security_group.eks_nodes.id
  referenced_security_group_id = aws_security_group.nlb.id
  from_port                    = 8000
  to_port                      = 8000
  ip_protocol                  = "tcp"

  tags = var.vpc_tags
}

resource "aws_vpc_security_group_ingress_rule" "nodes_from_nlb_https" {
  description                  = "Allow NLB traffic to Traefik HTTPS entrypoint"
  security_group_id            = aws_security_group.eks_nodes.id
  referenced_security_group_id = aws_security_group.nlb.id
  from_port                    = 8443
  to_port                      = 8443
  ip_protocol                  = "tcp"

  tags = var.vpc_tags
}

# Tailscale subnet router (moved from the tailscale-subnet-router module, TEAMDELTA-101)

resource "aws_security_group" "tailscale_router" {
  name_prefix = "${local.tailscale_router_name}-"
  description = "Tailscale subnet router. Outbound only, nothing connects in"
  vpc_id      = aws_vpc.main.id

  tags = merge(var.vpc_tags, {
    Name = local.tailscale_router_name
  })

  lifecycle {
    create_before_destroy = true
  }
}

#trivy:ignore:AWS-0104 Tailscale's coordination server, DERP relays and package repo are public with changing addresses
resource "aws_vpc_security_group_egress_rule" "tailscale_router_https" {
  description       = "Tailscale control plane, DERP relays, packages, Secrets Manager and the EKS API"
  security_group_id = aws_security_group.tailscale_router.id
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"

  tags = var.vpc_tags
}

#trivy:ignore:AWS-0104 WireGuard NAT traversal uses random UDP ports on laptops and runners
resource "aws_vpc_security_group_egress_rule" "tailscale_router_udp" {
  description       = "WireGuard, STUN and DNS"
  security_group_id = aws_security_group.tailscale_router.id
  ip_protocol       = "udp"
  from_port         = 0
  to_port           = 65535
  cidr_ipv4         = "0.0.0.0/0"

  tags = var.vpc_tags
}

resource "aws_vpc_security_group_ingress_rule" "cluster_from_tailscale_router" {
  description                  = "EKS API from the Tailscale subnet router"
  security_group_id            = var.cluster_security_group_id
  referenced_security_group_id = aws_security_group.tailscale_router.id
  ip_protocol                  = "tcp"
  from_port                    = 443
  to_port                      = 443

  tags = var.vpc_tags
}


resource "aws_vpc_security_group_ingress_rule" "cluster_from_nodes" {
  description                  = "Cluster SG inbound: allow all traffic from node SG"
  security_group_id            = var.cluster_security_group_id
  referenced_security_group_id = aws_security_group.eks_nodes.id
  ip_protocol                  = "-1"

  tags = var.vpc_tags
}

resource "aws_vpc_security_group_ingress_rule" "nodes_from_cluster" {
  description                  = "Node SG inbound: allow all traffic from cluster SG"
  security_group_id            = aws_security_group.eks_nodes.id
  referenced_security_group_id = var.cluster_security_group_id
  ip_protocol                  = "-1"

  tags = var.vpc_tags
}

resource "aws_vpc_security_group_egress_rule" "nodes_to_cluster" {
  description                  = "Node SG outbound: allow all traffic to cluster SG"
  security_group_id            = aws_security_group.eks_nodes.id
  referenced_security_group_id = var.cluster_security_group_id
  ip_protocol                  = "-1"

  tags = var.vpc_tags
}

resource "aws_vpc_security_group_egress_rule" "nlb_to_nodes_http" {
  description                  = "NLB SG outbound: allow TCP 8000 to Traefik on node SG"
  security_group_id            = aws_security_group.nlb.id
  referenced_security_group_id = aws_security_group.eks_nodes.id
  from_port                    = 8000
  to_port                      = 8000
  ip_protocol                  = "tcp"

  tags = var.vpc_tags
}

resource "aws_vpc_security_group_egress_rule" "nlb_to_nodes_https" {
  description                  = "NLB SG outbound: allow TCP 8443 to Traefik on node SG"
  security_group_id            = aws_security_group.nlb.id
  referenced_security_group_id = aws_security_group.eks_nodes.id
  from_port                    = 8443
  to_port                      = 8443
  ip_protocol                  = "tcp"

  tags = var.vpc_tags
}

resource "aws_vpc_security_group_egress_rule" "nodes_outbound_dns_udp" {
  description       = "Node SG outbound: allow UDP 53 to the internet for cert-manager DNS-01 checks"
  security_group_id = aws_security_group.eks_nodes.id
  ip_protocol       = "udp"
  from_port         = 53
  to_port           = 53
  #trivy:ignore:AWS-0104
  cidr_ipv4 = "0.0.0.0/0" # Public nameserver addresses aren't fixed

  tags = var.vpc_tags
}

resource "aws_vpc_security_group_egress_rule" "nodes_outbound_dns_tcp" {
  description       = "Node SG outbound: allow TCP 53 to the internet for cert-manager DNS-01 checks"
  security_group_id = aws_security_group.eks_nodes.id
  ip_protocol       = "tcp"
  from_port         = 53
  to_port           = 53
  #trivy:ignore:AWS-0104
  cidr_ipv4 = "0.0.0.0/0" # Public nameserver addresses aren't fixed

  tags = var.vpc_tags
}
