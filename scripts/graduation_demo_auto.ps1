<#
.SYNOPSIS
    Automated Quick Demo for Olist Federated Lakehouse Graduation Project
.DESCRIPTION
    This script brings up the infrastructure, produces data, and streams the logs 
    step-by-step for a polished, highly visual graduation presentation.
#>

$ErrorActionPreference = 'Stop'
$Encoding = [System.Text.Encoding]::UTF8

function Show-Header {
    param([string]$Title)
    Write-Host "`n========================================================" -ForegroundColor Cyan
    Write-Host ">>> $Title" -ForegroundColor Yellow
    Write-Host "========================================================`n" -ForegroundColor Cyan
}

function Show-LogStep {
    param([string]$Container, [int]$TailLines)
    Write-Host "[LOG] Showing last $($TailLines) lines of $Container..." -ForegroundColor Green
    # Use podman logs directly
    podman logs --tail $TailLines $Container
    Write-Host "`n"
}

Show-Header "Starting Olist Federated Lakehouse (V1 + V2)"

Write-Host "Bringing up Core, Monitoring, Orchestration, and Lakehouse containers..." -ForegroundColor White
# We run this detached
$Env:DOCKER_HOST = "npipe:////./pipe/podman-machine-default"
$composeCmd = "docker compose --profile monitoring --profile orchestration --profile lakehouse up -d"
Write-Host "Running: $composeCmd" -ForegroundColor DarkGray
Invoke-Expression $composeCmd

Write-Host "`n[INFO] Waiting 20 seconds for core databases and brokers to initialize..." -ForegroundColor Yellow
Start-Sleep -Seconds 20

Show-Header "Step 1: Change Data Capture & Ingestion"
Write-Host "Kafka is running. Producer is starting to stream nested JSON orders." -ForegroundColor White
# Start producer manually for the demo
docker compose start producer
Start-Sleep -Seconds 5
Show-LogStep -Container "olist-producer" -TailLines 10

Show-Header "Step 2: Stream Processing & Data Warehouse Loading"
Write-Host "PySpark Structured Streaming is consuming from Kafka, exploding arrays, and upserting to PostgreSQL." -ForegroundColor White
Start-Sleep -Seconds 5
Show-LogStep -Container "olist-spark" -TailLines 15

Show-Header "Step 3: dbt Transformations (Data Warehouse)"
Write-Host "Running dbt models to create the Gold Layer (fct_daily_sales)..." -ForegroundColor White
# We simulate a dbt run by executing it via docker exec, or simply show Airflow doing it.
Write-Host "[INFO] Airflow is scheduling this automatically. Let's look at the dbt container or Postgres logs." -ForegroundColor Green
Show-LogStep -Container "olist-postgres" -TailLines 10

Show-Header "Step 4: Lakehouse & Federation"
Write-Host "Trino is now active and federating queries across Iceberg, PostgreSQL, and ClickHouse." -ForegroundColor White
Show-LogStep -Container "olist-trino" -TailLines 10

Show-Header "Demo Pipeline Active!"
Write-Host "The pipeline is now running fully autonomously." -ForegroundColor Green
Write-Host "To view real-time dashboards, open:" -ForegroundColor Cyan
Write-Host " - Grafana: http://localhost:3000 (admin/admin)" -ForegroundColor Cyan
Write-Host " - Airflow: http://localhost:8080 (admin/admin)" -ForegroundColor Cyan
Write-Host " - Kafka UI: (via CLI or Marquez)" -ForegroundColor Cyan
Write-Host "`nTo manually walk the jury through the steps, follow: scripts/graduation_demo_manual.md" -ForegroundColor Yellow
