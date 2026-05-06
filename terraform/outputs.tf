output "redshift_endpoint" {
  description = "Redshift cluster endpoint"
  value       = module.redshift.endpoint
}

output "s3_bucket_arn" {
  description = "S3 raw bucket ARN"
  value       = module.s3.bucket_arn
}

output "redshift_role_arn" {
  description = "IAM role ARN for Redshift"
  value       = module.iam.redshift_role_arn
}
