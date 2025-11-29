# VPC
module "vpc" {
  source = "terraform-aws-modules/vpc/aws"

  name = var.name
  cidr = var.cidr

  azs              = var.azs
  private_subnets  = var.private_subnets
  database_subnets = var.database_subnets
  public_subnets   = var.public_subnets

  enable_nat_gateway     = true
  enable_dns_hostnames   = true
  enable_dns_support     = true
  one_nat_gateway_per_az = true

  tags = merge(
    {
      Name = var.name,
    },
    var.tags,
    var.vpc_tags
  )
}

# SG

# RDS
module "db" {
  source = "terraform-aws-modules/rds/aws"

  identifier = var.identifier

  engine                = var.engine
  engine_version        = var.engine_version
  major_engine_version  = var.major_engine_version
  family                = var.family
  instance_class        = var.instance_class
  allocated_storage     = var.allocated_storage
  max_allocated_storage = var.max_allocated_storage

  db_name  = var.db_name
  username = var.username
  port     = var.port

  tags = merge(
    {
      Name = var.identifier,
    },
    var.tags,
    var.db_instance_tags
  )
}

# EC2

# Route53
