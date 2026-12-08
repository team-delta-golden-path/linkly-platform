resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${var.environment}-vpc"
  }

}

resource "aws_default_security_group" "main_sg" {
  vpc_id = aws_vpc.main.id

  ingress = []
  egress  = []

  tags = {
    Name = "default-sg-deny-all"
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

data "aws_region" "london" {}

resource "aws_subnet" "public" {
  count = var.environment == "prod" ? 3 : 1

  vpc_id                  = aws_vpc.main.id
  availability_zone       = data.aws_availability_zones.available.names[count.index]
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, count.index)
  map_public_ip_on_launch = false

  tags = {
    Name                     = "${var.environment}-public-${count.index + 1}"
    "kubernetes.io/role/elb" = "1" # within our service.yaml we can reference our nlb in our public subnet using "service.beta.kubernetes.io/aws-load-balancer-scheme: internet-facing" rather than hardcoding subnet ids
  }
}

resource "aws_subnet" "private" {
  count = var.environment == "prod" ? 3 : 2  # 2 subnets across 2 azs a requirement for eks auto mode but we will only schedule on one in devv using node pools

  vpc_id                  = aws_vpc.main.id
  availability_zone       = data.aws_availability_zones.available.names[count.index]
  cidr_block              = cidrsubnet(var.vpc_cidr, 4, count.index + 1)
  map_public_ip_on_launch = false

  tags = {
    Name                              = "${var.environment}-private-${count.index + 1}"
  }
}

resource "aws_eip" "nat" {
  count  = 1
  domain = "vpc"

  tags = {
    Name = "nat-eip-${count.index + 1}"
  }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.environment}-igw"
  }
}

#### NAT

resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat[0].id
  subnet_id     = aws_subnet.public[0].id

  depends_on = [aws_internet_gateway.main]

  tags = {
    Name = "${var.environment}-nat"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.environment}-public-route-table"
  }
}

resource "aws_route" "public_internet" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.main.id
}

resource "aws_route_table_association" "public" {
  count = length(aws_subnet.public)

  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.environment}-private-route-table"
  }
}

resource "aws_route" "private_nat" {
  route_table_id         = aws_route_table.private.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.main.id
}

resource "aws_route_table_association" "private" {
  count = length(aws_subnet.private)

  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private.id
}

resource "aws_vpc_endpoint" "s3" {
  vpc_id            = aws_vpc.main.id
  service_name      = "com.amazonaws.${data.aws_region.current.region}.s3"
  vpc_endpoint_type = "Gateway"

  route_table_ids = [aws_route_table.private.id]

  tags = {
    Name = "${var.environment}-s3-endpoint"
  }
}

# Security Groups

resource "aws_security_group" "nlb" {
  name        = "${var.nlb_sg_name}-${var.environment}"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "${var.nlb_sg_name}-${var.environment}"
  }
}

resource "aws_security_group_rule" "nlb_http" {
  type              = "ingress"
  description       = "Allow HTTP traffic, wil be redirected to HTTPS"
  security_group_id = aws_security_group.nlb.id
  from_port         = 80
  to_port           = 80
  protocol          = "tcp"
  cidr_blocks       = ["0.0.0.0/0"]
}

resource "aws_security_group_rule" "nlb_https" {
  type              = "ingress"
  description       = "Allow inbound HTTPS traffic"
  security_group_id = aws_security_group.nlb.id
  from_port         = 443
  to_port           = 443
  protocol          = "tcp"
  cidr_blocks       = ["0.0.0.0/0"]
}

resource "aws_security_group_rule" "nlb_to_traefik_http" {
  type                     = "egress"
  description              = "Allow outbound traffic to Traefik HTTP entrypoint"
  security_group_id        = aws_security_group.nlb.id
  source_security_group_id = aws_security_group.eks_nodes.id
  from_port                = 8000
  to_port                  = 8000
  protocol                 = "tcp"
}

resource "aws_security_group_rule" "nlb_to_traefik_https" {
  type                     = "egress"
  description              = "Allow outbound traffic to Traefik HTTPS entrypoint"
  security_group_id        = aws_security_group.nlb.id
  source_security_group_id = aws_security_group.eks_nodes.id
  from_port                = 8443
  to_port                  = 8443
  protocol                 = "tcp"
}

resource "aws_security_group" "eks_nodes" {
  name        = "${var.eks_nodes_sg_name}-${var.environment}"
  description = "Security group for EKS worker nodes"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "${var.eks_nodes_sg_name}-${var.environment}"
  }
}

resource "aws_security_group_rule" "node_to_node" {
  type              = "ingress"
  description       = "Allow unrestricted node to node communication" #temporary just to get stuff running we'll implement network policies along with sgs, if we get time we'll tighten down the sg infra side
  security_group_id = aws_security_group.eks_nodes.id
  from_port         = 0
  to_port           = 0
  protocol          = "-1"
  self              = true
}

resource "aws_security_group_rule" "nodes_outbound" {
  type              = "egress"
  security_group_id = aws_security_group.eks_nodes.id
  from_port         = 0
  to_port           = 0
  protocol          = "-1"
  cidr_blocks       = ["0.0.0.0/0"]
}

resource "aws_security_group_rule" "nodes_from_nlb_http" {
  type                     = "ingress"
  description              = "Allow NLB traffic to Traefik HTTP entrypoint"
  security_group_id        = aws_security_group.eks_nodes.id
  source_security_group_id = aws_security_group.nlb.id
  from_port                = 8000
  to_port                  = 8000
  protocol                 = "tcp"
}

resource "aws_security_group_rule" "nodes_from_nlb_https" {
  type                     = "ingress"
  description              = "Allow NLB traffic to Traefik HTTPS entrypoint"
  security_group_id        = aws_security_group.eks_nodes.id
  source_security_group_id = aws_security_group.nlb.id
  from_port                = 8443
  to_port                  = 8443
  protocol                 = "tcp"
}