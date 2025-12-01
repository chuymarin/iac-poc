locals {
  region      = "us-east-1"
  owner       = "chuymarin"
  repository  = "iac-poc-prod"
  environment = "prod"

  vpc = {
    name = "iac-poc-prod-vpc"
    cidr = "20.0.0.0/16"

    azs              = slice(data.aws_availability_zones.available.names, 0, 3)
    private_subnets  = ["20.0.10.0/24", "20.0.11.0/24", "20.0.12.0/24"]
    database_subnets = ["20.0.20.0/24", "20.0.21.0/24", "20.0.22.0/24"]
    public_subnets   = ["20.0.30.0/24", "20.0.31.0/24", "20.0.32.0/24"]
  }

  rds = {
    identifier            = "iac-poc-prod-db"
    engine                = "postgres"
    engine_version        = "18"
    major_engine_version  = "18"
    family                = "postgres18"
    instance_class        = "db.t4g.small"
    allocated_storage     = 5
    max_allocated_storage = 10

    db_name  = "iacpocdb"
    username = "iac_poc_db"
    port     = 5432
  }

  ec2 = {
    ami           = data.aws_ami.amazon_linux.id
    instance_type = "t3.micro"
    key_name      = "chuymarin"
    iam_role_name = "ec2-s3-read-only"
  }

  app = {
    s3_bucket_name = "chuymarin-app-poc"
    app_zip_file   = "app-poc.zip"
    secret_arn     = null # Will use ARN from RDS module automatically
    app_port       = 5000
  }

  alb = {
    certificate_arn   = "arn:aws:acm:${local.region}:${data.aws_caller_identity.current.account_id}:certificate/a6d27d39-5851-4c8e-8019-ad20633c4d7c"
    domain_name       = "prod-app-poc.chuymarin.com"
    route53_zone_name = "chuymarin.com"
  }
}
