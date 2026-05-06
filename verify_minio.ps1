#Requires -Version 5.1
$ErrorActionPreference = "Continue"

$LogDir = Join-Path $PWD "logs"
if (-not (Test-Path $LogDir)) { New-Item -ItemType Directory -Path $LogDir | Out-Null }

$LogFile = Join-Path $LogDir "verify_minio_logs.log"
$ErrorFile = Join-Path $LogDir "verify_minio_errors.log"

if (Test-Path $LogFile) { Remove-Item $LogFile }
if (Test-Path $ErrorFile) { Remove-Item $ErrorFile }

# Try to match the exact podman compose network. Typically foldername_default.
$netName = podman network ls --format "{{.Name}}" | Select-String "dpro_default|DPro_default" | Select-Object -First 1
if (-not $netName) { $netName = "host" }

Write-Host "Verifying MinIO Data Ingestion using ephemeral mc container on network $netName..."
$minioCommand = "mc alias set myminio http://olist-minio:9000 minioadmin minioadmin && mc ls myminio/olist-raw/orders/"
podman run --rm --network $netName --entrypoint /bin/sh minio/mc:latest -c $minioCommand >> $LogFile 2>> $ErrorFile

Write-Host "MinIO Verification Complete. Check $LogFile and $ErrorFile"
