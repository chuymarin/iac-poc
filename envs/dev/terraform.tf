terraform {
  backend "s3" {
    region       = "us-east-1"
    key          = "chuymarin/iac-poc/terraform.tfstate"
    bucket       = "chuymarin-terraform-state-backend"
    use_lockfile = true
    encrypt      = true
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}
