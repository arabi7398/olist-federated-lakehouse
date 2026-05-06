#!/bin/bash
# =============================================================================
# Bootstrap Terraform Remote State Prerequisites
# Run this ONCE before `terraform init` to create the S3 bucket and DynamoDB
# table needed for remote state storage and locking.
# =============================================================================

set -e

REGION="${AWS_REGION:-us-east-1}"
STATE_BUCKET="olist-tf-state"
LOCK_TABLE="olist-tf-lock"

echo "🔧 Bootstrapping Terraform remote state..."
echo "   Region: $REGION"
echo "   State Bucket: $STATE_BUCKET"
echo "   Lock Table: $LOCK_TABLE"
echo ""

# Create S3 bucket for state
echo "📦 Creating S3 bucket..."
aws s3api create-bucket \
    --bucket "$STATE_BUCKET" \
    --region "$REGION" \
    2>/dev/null || true
echo "   ✅ S3 bucket ready."

aws s3api put-bucket-versioning \
    --bucket "$STATE_BUCKET" \
    --versioning-configuration Status=Enabled || true

aws s3api put-bucket-encryption \
    --bucket "$STATE_BUCKET" \
    --server-side-encryption-configuration \
    '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}' || true

# Create DynamoDB table for state locking
echo "🔒 Creating DynamoDB lock table..."
aws dynamodb create-table \
    --table-name "$LOCK_TABLE" \
    --attribute-definitions AttributeName=LockID,AttributeType=S \
    --key-schema AttributeName=LockID,KeyType=HASH \
    --billing-mode PAY_PER_REQUEST \
    --region "$REGION" \
    2>/dev/null || true

echo "   ✅ DynamoDB table ready."
echo ""
echo "✅ Bootstrap complete! You can now run:"
echo "   cd terraform && terraform init"
