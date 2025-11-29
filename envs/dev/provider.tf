provider "aws" {
  region = local.region

  default_tags {
    tags = {
      Owner        = local.owner
      Repository   = local.repository
      Environment  = local.environment
      Terraform    = "true"
    }
  }
}
