module "poc" {
  source = "../../modules/poc"

  name             = local.vpc.name
  cidr             = local.vpc.cidr
  azs              = local.vpc.azs
  private_subnets  = local.vpc.private_subnets
  database_subnets = local.vpc.database_subnets
  public_subnets   = local.vpc.public_subnets

  tags     = {}
  vpc_tags = {}
}