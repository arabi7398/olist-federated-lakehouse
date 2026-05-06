terraform {
  required_version = ">= 1.6"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  backend "s3" {
    bucket         = "olist-tf-state"
    key            = "olist/terraform.tfstate"
    region         = "us-east-1"
    dynamodb_table = "olist-tf-lock"
    encrypt        = true
  }
}

provider "aws" {
  region = var.aws_region
}

# ── Modules ──────────────────────────────────────────────────────────────────

module "s3" {
  source      = "./modules/s3"
  bucket_name = var.s3_bucket_raw
  environment = var.environment
}

module "iam" {
  source      = "./modules/iam"
  environment = var.environment
  s3_bucket_arn = module.s3.bucket_arn
}

module "redshift" {
  source          = "./modules/redshift"
  cluster_id      = var.redshift_cluster_id
  database_name   = var.redshift_database
  master_username = var.redshift_username
  master_password = var.redshift_password
  node_type       = var.redshift_node_type
  iam_role_arn    = module.iam.redshift_role_arn
  environment     = var.environment
}
