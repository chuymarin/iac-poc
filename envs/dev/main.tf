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

  tags = {}

}