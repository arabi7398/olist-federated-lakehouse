#!/bin/bash
# =============================================================================
# Terraform Destroy — Teardown all AWS resources to avoid costs
# =============================================================================

set -e

echo "⚠️  WARNING: This will destroy ALL AWS resources provisioned by Terraform!"
echo "   This includes: Redshift cluster, S3 buckets, IAM roles"
echo ""
read -p "Are you sure? (type 'yes' to confirm): " confirm

if [ "$confirm" = "yes" ]; then
    echo "🗑️ Destroying resources..."
    terraform destroy -auto-approve
    echo ""
    echo "✅ All AWS resources destroyed."
    echo "   (Note: Remote state bucket and DynamoDB table are NOT destroyed.)"
else
    echo "❌ Cancelled."
fi
