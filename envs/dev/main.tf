module "poc" {
  source = "../../modules/poc"

  # VPC Values
  name             = local.vpc.name
  cidr             = local.vpc.cidr
  azs              = local.vpc.azs
  private_subnets  = local.vpc.private_subnets
  database_subnets = local.vpc.database_subnets
  public_subnets   = local.vpc.public_subnets
  vpc_tags         = {}

  # RDS Values
  identifier            = local.rds.identifier
  engine                = local.rds.engine
  engine_version        = local.rds.engine_version
  major_engine_version  = local.rds.major_engine_version
  family                = local.rds.family
  instance_class        = local.rds.instance_class
  allocated_storage     = local.rds.allocated_storage
  max_allocated_storage = local.rds.max_allocated_storage
  db_name               = local.rds.db_name
  username              = local.rds.username
  port                  = local.rds.port

  # EC2 Values
  ami           = local.ec2.ami
  instance_type = local.ec2.instance_type
  key_name      = local.ec2.key_name
  iam_role_name = local.ec2.iam_role_name

  # App Values
  s3_bucket_name = local.app.s3_bucket_name
  app_zip_file   = local.app.app_zip_file
  app_port       = local.app.app_port
  secret_name    = local.app.secret_name

  # Region
  region = local.region

  # ALB Values
  certificate_arn   = local.alb.certificate_arn
  domain_name       = local.alb.domain_name
  route53_zone_name = local.alb.route53_zone_name

  tags = {}

}