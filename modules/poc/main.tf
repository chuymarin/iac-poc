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
  source = "terraform-aws-modules/security-group/aws"

  name        = "alb-sg"
  description = "ALB SG"
  vpc_id      = module.vpc.vpc_id

  ingress_with_cidr_blocks = [
    {
      from_port   = 80
      to_port     = 80
      protocol    = "tcp"
      cidr_blocks = "0.0.0.0/0"
      description = "HTTP from internet"
    },
    {
      from_port   = 443
      to_port     = 443
      protocol    = "tcp"
      cidr_blocks = "0.0.0.0/0"
      description = "HTTPS from internet"
    }
  ]

  egress_rules = ["all-all"]

  tags = merge(
    {
      Name = "alb-sg"
    },
    var.tags
  )
}

module "ec2_sg" {
  source = "terraform-aws-modules/security-group/aws"

  name        = "ec2-sg"
  description = "Private EC2 SG"
  vpc_id      = module.vpc.vpc_id

  ingress_with_source_security_group_id = [
    {
      from_port                = var.app_port
      to_port                  = var.app_port
      protocol                 = "tcp"
      source_security_group_id = module.alb_sg.security_group_id
      description              = "Application port from ALB"
    },
    {
      from_port                = 80
      to_port                  = 80
      protocol                 = "tcp"
      source_security_group_id = module.alb_sg.security_group_id
      description              = "HTTP health check from ALB"
    }
  ]

  ingress_with_cidr_blocks = [
    {
      from_port   = 80
      to_port     = 80
      protocol    = "tcp"
      cidr_blocks = var.cidr
      description = "HTTP from VPC CIDR"
    },
    {
      from_port   = var.app_port
      to_port     = var.app_port
      protocol    = "tcp"
      cidr_blocks = var.cidr
      description = "Application port from VPC CIDR"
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
  description = "Private Database SG"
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
  # Get the ARN of the RDS master user secret
  db_secret_arn = try(module.db.db_instance_master_user_secret_arn, "")

  # Create a hash of user_data to force instance replacement when it changes
  user_data_hash = var.user_data_script_path != null && var.s3_bucket_name != null ? md5(base64encode(templatefile("${path.module}/${var.user_data_script_path}", {
    s3_bucket    = var.s3_bucket_name
    app_zip_file = var.app_zip_file
    app_port     = var.app_port
    secret_arn   = var.secret_arn != null ? var.secret_arn : local.db_secret_arn
    aws_region   = var.region
  }))) : ""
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

# EC2 - COMENTADO PARA BACKUP
# module "ec2" {
#   source = "terraform-aws-modules/ec2-instance/aws"
#   count  = length(var.azs)
#
#   name                   = "instance-${var.azs[count.index]}${local.user_data_hash != "" ? "-${substr(local.user_data_hash, 0, 8)}" : ""}"
#   ami                    = var.ami
#   instance_type          = var.instance_type
#   key_name               = var.key_name
#   subnet_id              = module.vpc.private_subnets[count.index]
#   vpc_security_group_ids = [module.ec2_sg.security_group_id]
#   create_security_group  = false
#   iam_instance_profile   = aws_iam_instance_profile.ec2_profile.name
#   user_data = var.user_data_script_path != null && var.s3_bucket_name != null ? base64encode(templatefile("${path.module}/${var.user_data_script_path}", {
#     s3_bucket    = var.s3_bucket_name
#     app_zip_file = var.app_zip_file
#     app_port     = var.app_port
#     secret_name  = var.secret_name != null ? var.secret_name : local.db_secret_name
#     aws_region   = var.region
#   })) : null
#
#   tags = merge(
#     {
#       Name         = "instance-${var.azs[count.index]}",
#       UserDataHash = local.user_data_hash
#     },
#     var.tags,
#     var.ec2_instance_tags
#   )
# }

# Route53 Zone Data Source
data "aws_route53_zone" "main" {
  count = var.route53_zone_name != null ? 1 : 0
  name  = var.route53_zone_name
}

# ALB
module "alb" {
  source = "terraform-aws-modules/alb/aws"

  name    = "${var.name}-alb"
  vpc_id  = module.vpc.vpc_id
  subnets = module.vpc.public_subnets

  security_groups = [module.alb_sg.security_group_id]

  enable_deletion_protection = false
  internal                   = false

  listeners = {
    http-redirect = {
      port     = 80
      protocol = "HTTP"
      redirect = {
        port        = "443"
        protocol    = "HTTPS"
        status_code = "HTTP_301"
      }
    }
    https = {
      port            = 443
      protocol        = "HTTPS"
      certificate_arn = var.certificate_arn
      forward = {
        target_group_key = "app-instances"
      }
    }
  }

  target_groups = {
    app-instances = {
      name_prefix       = "poc-tg"
      protocol          = "HTTP"
      port              = 80
      target_type       = "instance"
      create_attachment = false

      health_check = {
        enabled             = true
        path                = "/"
        protocol            = "HTTP"
        port                = "traffic-port"
        healthy_threshold   = 2
        unhealthy_threshold = 2
        timeout             = 5
        interval            = 30
        matcher             = "200-399"
      }
    }
  }

  route53_records = var.domain_name != null && var.route53_zone_name != null ? {
    app = {
      name    = var.domain_name
      type    = "A"
      zone_id = data.aws_route53_zone.main[0].zone_id
    }
  } : {}

  tags = merge(
    {
      Name = "${var.name}-alb"
    },
    var.tags
  )
}

# Launch Template
resource "aws_launch_template" "app" {
  name_prefix   = "${var.name}-lt-"
  image_id      = var.ami
  instance_type = var.instance_type
  key_name      = var.key_name

  vpc_security_group_ids = [module.ec2_sg.security_group_id]

  iam_instance_profile {
    name = aws_iam_instance_profile.ec2_profile.name
  }

  user_data = var.user_data_script_path != null && var.s3_bucket_name != null ? base64encode(templatefile("${path.module}/${var.user_data_script_path}", {
    s3_bucket    = var.s3_bucket_name
    app_zip_file = var.app_zip_file
    app_port     = var.app_port
    secret_arn   = var.secret_arn != null ? var.secret_arn : local.db_secret_arn
    aws_region   = var.region
  })) : null

  tag_specifications {
    resource_type = "instance"
    tags = merge(
      {
        Name         = "${var.name}-instance"
        UserDataHash = local.user_data_hash
      },
      var.tags,
      var.ec2_instance_tags
    )
  }

  lifecycle {
    create_before_destroy = true
  }
}

# Auto Scaling Group
resource "aws_autoscaling_group" "app" {
  name                      = "${var.name}-asg"
  vpc_zone_identifier       = module.vpc.private_subnets
  target_group_arns         = [module.alb.target_groups["app-instances"].arn]
  health_check_type         = "ELB"
  health_check_grace_period = 300

  min_size         = length(var.azs)
  max_size         = length(var.azs)
  desired_capacity = length(var.azs)

  launch_template {
    id      = aws_launch_template.app.id
    version = "$Latest"
  }

  tag {
    key                 = "Name"
    value               = "${var.name}-asg"
    propagate_at_launch = true
  }

  dynamic "tag" {
    for_each = var.tags
    content {
      key                 = tag.key
      value               = tag.value
      propagate_at_launch = true
    }
  }

  lifecycle {
    create_before_destroy = true
  }
}
