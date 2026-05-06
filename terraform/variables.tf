variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
  default     = "dev"
}

variable "s3_bucket_raw" {
  description = "S3 bucket for raw data"
  type        = string
  default     = "olist-raw"
}

variable "redshift_cluster_id" {
  description = "Redshift cluster identifier"
  type        = string
  default     = "olist-cluster"
}

variable "redshift_database" {
  description = "Redshift database name"
  type        = string
  default     = "olist"
}

variable "redshift_username" {
  description = "Redshift master username"
  type        = string
  sensitive   = true
}

variable "redshift_password" {
  description = "Redshift master password"
  type        = string
  sensitive   = true
}

variable "redshift_node_type" {
  description = "Redshift node type"
  type        = string
  default     = "dc2.large"
}
