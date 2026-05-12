<#
.SYNOPSIS
    Robust Layered Startup Script for Olist Federated Lakehouse
.DESCRIPTION
    Starts the container stack in logical layers, verifying health to prevent WSL/Podman resource exhaustion.
#>

$ErrorActionPreference = "Stop"
$env:DOCKER_HOST="npipe:////./pipe/podman-machine-default"

Write-Host "`n====================================================" -ForegroundColor Cyan
Write-Host "🚀 STARTING OLIST FEDERATED LAKEHOUSE (STAGGERED)" -ForegroundColor Cyan
Write-Host "====================================================" -ForegroundColor Cyan

# --- LAYER 1: Core Storage & Messaging ---
Write-Host "`n[1/5] Starting Core Databases & Kafka..." -ForegroundColor Gray
docker compose up -d postgres sqlserver mongodb kafka minio | Out-Null

Write-Host "Waiting for core services to become healthy..." -ForegroundColor Gray
$CoreContainers = @("olist-postgres", "olist-sqlserver", "olist-mongodb", "olist-kafka", "olist-minio")
foreach ($container in $CoreContainers) {
    $healthy = $false
    $retry = 0
    while (-not $healthy -and $retry -lt 30) {
        $status = podman inspect $container --format "{{.State.Health.Status}}" 2>$null
        if ($status -eq "healthy") {
            $healthy = $true
            Write-Host "  -> $container is HEALTHY" -ForegroundColor Green
        } else {
            Start-Sleep -Seconds 5
            $retry++
        }
    }
}

# --- LAYER 2: Init Scripts & Registry ---
Write-Host "`n[2/5] Starting Schema Registry & Database Inits..." -ForegroundColor Gray
docker compose up -d schema-registry kafka-init sqlserver-init mongodb-init minio-init | Out-Null
Start-Sleep -Seconds 15

# --- LAYER 3: Processing & Lakehouse ---
Write-Host "`n[3/5] Starting Spark & Lakehouse Engines..." -ForegroundColor Gray
docker compose up -d spark trino clickhouse iceberg-rest | Out-Null
Start-Sleep -Seconds 15

# --- LAYER 4: Orchestration Layer ---
Write-Host "`n[4/5] Starting Orchestration Stack..." -ForegroundColor Gray
docker compose --profile orchestration up -d | Out-Null
# docker compose --profile ml up -d | Out-Null
Start-Sleep -Seconds 15

# --- LAYER 5: Traffic Generation ---
Write-Host "`n[5/5] Starting Producer to pump real-time traffic..." -ForegroundColor Gray
docker compose start producer | Out-Null

Write-Host "`n====================================================" -ForegroundColor Green
Write-Host "✅ LAKEHOUSE INITIALIZATION COMPLETE" -ForegroundColor Green
Write-Host "Heavy validation checks have been bypassed." -ForegroundColor Gray
Write-Host "Please run '.\verify_all_services.ps1' to perform the final walkthrough test." -ForegroundColor Cyan
Write-Host "====================================================" -ForegroundColor Green
