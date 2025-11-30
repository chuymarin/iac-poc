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
module "alb_sg" {
  source = "terraform-aws-modules/security-group/aws//modules/http-80"

  name        = "alb-sg"
  description = "Security group for ALB with HTTP port open from internet"
  vpc_id      = module.vpc.vpc_id

  ingress_cidr_blocks = ["0.0.0.0/0"]
}

module "ec2_sg" {
  source = "terraform-aws-modules/security-group/aws"

  name        = "ec2-sg"
  description = "Security group for EC2 with HTTP port open only from ALB"
  vpc_id      = module.vpc.vpc_id

  ingress_with_source_security_group_id = [
    {
      from_port                = 80
      to_port                  = 80
      protocol                 = "tcp"
      source_security_group_id = module.alb_sg.security_group_id
      description              = "HTTP from ALB"
    }
  ]

  egress_rules = ["all-all"]

  tags = merge(
    {
      Name = "ec2-sg"
    },
    var.tags
  )
}

module "db_sg" {
  source = "terraform-aws-modules/security-group/aws"

  name        = "db-sg"
  description = "Security group for db-sg with Postgresql ports open from ec2_sg"
  vpc_id      = module.vpc.vpc_id

  ingress_with_source_security_group_id = [
    {
      from_port                = 5432
      to_port                  = 5432
      protocol                 = "tcp"
      source_security_group_id = module.ec2_sg.security_group_id
      description              = "PostgreSQL from EC2"
    }
  ]

  egress_rules = ["all-all"]

  tags = merge(
    {
      Name = "db-sg"
    },
    var.tags
  )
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

  manage_master_user_password = true

  tags = merge(
    {
      Name = var.identifier,
    },
    var.tags,
    var.db_instance_tags
  )
}

locals {
  db_secret_name = try(
    join("-", slice(split("-", split("secret:", module.db.db_instance_master_user_secret[0].secret_arn)[1]), 0, length(split("-", split("secret:", module.db.db_instance_master_user_secret[0].secret_arn)[1])) - 1)),
    ""
  )
}

# IAM Instance Profile using existing role
data "aws_caller_identity" "current" {}

data "aws_iam_role" "ec2_role" {
  name = var.iam_role_name
}

resource "aws_iam_instance_profile" "ec2_profile" {
  name = "${var.name}-ec2-profile"
  role = data.aws_iam_role.ec2_role.name

  tags = merge(
    {
      Name = "${var.name}-ec2-profile"
    },
    var.tags
  )
}

# EC2
module "ec2" {
  source = "terraform-aws-modules/ec2-instance/aws"
  count  = length(var.azs)

  name                   = "instance-${var.azs[count.index]}"
  ami                    = var.ami
  instance_type          = var.instance_type
  key_name               = var.key_name
  subnet_id              = module.vpc.private_subnets[count.index]
  vpc_security_group_ids = [module.ec2_sg.security_group_id]
  create_security_group  = false
  iam_instance_profile   = aws_iam_instance_profile.ec2_profile.name
  user_data = var.user_data_script_path != null && var.s3_bucket_name != null ? base64encode(templatefile("${path.module}/${var.user_data_script_path}", {
    s3_bucket    = var.s3_bucket_name
    app_zip_file = var.app_zip_file
    app_port     = var.app_port
    secret_name  = var.secret_name != null ? var.secret_name : local.db_secret_name
    aws_region   = var.region
  })) : null

  tags = merge(
    {
      Name = "instance-${var.azs[count.index]}",
    },
    var.tags,
    var.ec2_instance_tags
  )
}

# Route53
