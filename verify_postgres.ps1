#Requires -Version 5.1
$ErrorActionPreference = "Continue"

$LogDir = Join-Path $PWD "logs"
if (-not (Test-Path $LogDir)) { New-Item -ItemType Directory -Path $LogDir | Out-Null }

$LogFile = Join-Path $LogDir "verify_postgres_logs.log"
$ErrorFile = Join-Path $LogDir "verify_postgres_errors.log"

if (Test-Path $LogFile) { Remove-Item $LogFile }
if (Test-Path $ErrorFile) { Remove-Item $ErrorFile }

Write-Host "Verifying PostgreSQL Data Ingestion..."
$psqlCommand = "SELECT order_status, count(*) as count FROM fact_orders GROUP BY order_status;"
podman exec olist-postgres psql -U olist_user -d olist -c $psqlCommand >> $LogFile 2>> $ErrorFile

Write-Host "PostgreSQL Verification Complete. Check $LogFile and $ErrorFile"
