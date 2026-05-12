<#
.SYNOPSIS
    Pipeline Auto-Fix Script
.DESCRIPTION
    Resolves Postgres recovery mode loops and restarts dependent services (Airflow & Spark).
#>

$ErrorActionPreference = "Stop"
$env:DOCKER_HOST = "npipe:////./pipe/podman-machine-default"

Write-Host "`n[FIX] 1. Restarting PostgreSQL to clear recovery mode..." -ForegroundColor Cyan
podman restart olist-postgres | Out-Null
Start-Sleep -Seconds 10

Write-Host "[FIX] 2. Waiting for PostgreSQL to become healthy..." -ForegroundColor Cyan
$maxRetries = 12
$retryCount = 0
$isHealthy = $false

while ($retryCount -lt $maxRetries) {
    $status = podman inspect olist-postgres --format "{{.State.Health.Status}}" 2>$null
    if ($status -eq "healthy") {
        Write-Host "  -> PostgreSQL is HEALTHY" -ForegroundColor Green
        $isHealthy = $true
        break
    }
    Write-Host "  -> Waiting for Postgres (Current status: $($status))..." -ForegroundColor Gray
    Start-Sleep -Seconds 5
    $retryCount++
}

if (-not $isHealthy) {
    Write-Host "[ERR] PostgreSQL failed to become healthy. Manual intervention required." -ForegroundColor Red
    exit 1
}

Write-Host "`n[FIX] 3. Restarting Airflow Webserver & Scheduler..." -ForegroundColor Cyan
docker compose --profile orchestration restart | Out-Null

Write-Host "`n[FIX] 4. Restarting Spark to resume data ingestion..." -ForegroundColor Cyan
docker compose restart spark | Out-Null

Write-Host "`n[FIX] 5. Waiting 20 seconds for Spark to process the Kafka backlog..." -ForegroundColor Cyan
Start-Sleep -Seconds 20

Write-Host "`n[OK] Fix applied successfully! Please run .\verify_all_services.ps1 again." -ForegroundColor Green
