locals {
  region      = "us-east-1"
  owner       = "chuymarin"
  repository  = "iac-poc"
  environment = "dev"

  vpc = {
    name = "iac-poc-vpc"
    cidr = "10.0.0.0/16"

    azs              = slice(data.aws_availability_zones.available.names, 0, 3)
    private_subnets  = ["10.0.10.0/24", "10.0.11.0/24", "10.0.12.0/24"]
    database_subnets = ["10.0.20.0/24", "10.0.21.0/24", "10.0.22.0/24"]
    public_subnets   = ["10.0.30.0/24", "10.0.31.0/24", "10.0.32.0/24"]
  }

  rds = {
    identifier            = "iac-poc-db"
    engine                = "postgres"
    engine_version        = "18"
    major_engine_version  = "18"
    family                = "postgres18"
    instance_class        = "db.t4g.small"
    allocated_storage     = 5
    max_allocated_storage = 10

    db_name  = "iac-poc-db"
    username = "iac-poc-db"
    port     = 5432
  }
}
