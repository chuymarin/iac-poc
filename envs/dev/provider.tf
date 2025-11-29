provider "aws" {
  region = local.region

  default_tags {
    tags = {
      Application  = local.application
      Owner        = local.owner
      Environment  = local.environment
      Terraform    = "true"
    }
  }
}
