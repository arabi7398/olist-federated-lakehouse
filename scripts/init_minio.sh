#!/bin/sh
# =============================================================================
# MinIO Initialization Script
# Creates the S3 mock buckets for local development.
# =============================================================================

echo 'Configuring MinIO...'

# Wait for MinIO to be ready
mc alias set local http://minio:9000 ${MINIO_ROOT_USER:-minioadmin} ${MINIO_ROOT_PASSWORD:-minioadmin}

# Create buckets idempotently
mc mb --ignore-existing local/olist-raw
mc mb --ignore-existing local/olist-checkpoints

echo 'MinIO buckets created successfully.'
