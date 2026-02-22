terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region                      = var.region
  access_key                  = "test"
  secret_key                  = "test"
  skip_credentials_validation = true
  skip_requesting_account_id  = true
  s3_use_path_style           = true

  endpoints {
    apigateway = var.endpoint_host
    dynamodb   = var.endpoint_host
    iam        = var.endpoint_host
    lambda     = var.endpoint_host
    logs       = var.endpoint_host
    sns        = var.endpoint_host
    sfn        = var.endpoint_host
    events     = var.endpoint_host
    # scheduler    = var.endpoint_host  # si aplica y tu LocalStack lo soporta
  }
}