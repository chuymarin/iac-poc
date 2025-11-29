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
module "ec2_sg" {
  source = "terraform-aws-modules/security-group/aws//modules/http-80"

  name        = "ec2-sg"
  description = "Security group for ec2-sg with HTTP ports open within VPC"
  vpc_id      = module.vpc.vpc_id

  ingress_cidr_blocks = [var.cidr]
}

module "db_sg" {
  source = "terraform-aws-modules/security-group/aws//modules/postgresql"

  name        = "db-sg"
  description = "Security group for db-sg with Postgresql ports open from ec2_sg"
  vpc_id      = module.vpc.vpc_id

  ingress_with_source_security_group_id = [
    {
      rule                     = "postgresql-tcp"
      source_security_group_id = module.ec2_sg.security_group_id
    }
  ]
}


# RDS
module "db" {
  source = "terraform-aws-modules/rds/aws"

  identifier = var.identifier

  subnet_ids             = module.vpc.database_subnets
  create_db_subnet_group = true
  vpc_security_group_ids = [module.db_sg.security_group_id]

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
module "ec2" {
  source  = "terraform-aws-modules/ec2-instance/aws"
  count   = length(var.azs)

  name                   = "instance-${var.azs[count.index]}"
  ami                    = var.ami
  instance_type          = var.instance_type
  key_name               = var.key_name
  subnet_id              = module.vpc.private_subnets[count.index]
  vpc_security_group_ids = [module.ec2_sg.security_group_id]
  create_security_group  = false
  user_data              = var.user_data_script_path != null ? base64encode(file("${path.module}/${var.user_data_script_path}")) : null

  tags = merge(
    {
      Name = "instance-${var.azs[count.index]}",
    },
    var.tags,
    var.ec2_instance_tags
  )
}

# Route53
