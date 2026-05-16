<#
.SYNOPSIS
    End-to-End V1 Pipeline Verification Script
.DESCRIPTION
    Checks the health of all core containers, orchestration components, web endpoints, and data flows.
#>

$ErrorActionPreference = "Stop"

# Use Podman pipe
$env:DOCKER_HOST = "npipe:////./pipe/podman-machine-default"

function Write-Header {
    param([string]$Text)
    Write-Host "`n[HDR] ========== $($Text) ==========" -ForegroundColor Cyan
}

function Write-OK {
    param([string]$Text)
    Write-Host "[OK] $($Text)" -ForegroundColor Green
}

function Write-Info {
    param([string]$Text)
    Write-Host "[INFO] $($Text)" -ForegroundColor Gray
}

function Write-Err {
    param([string]$Text)
    Write-Host "[ERR] $($Text)" -ForegroundColor Red
}

Write-Header "1. CORE CONTAINERS STATUS"
$coreContainers = @("olist-kafka", "olist-schema-registry", "olist-sqlserver", "olist-mongodb", "olist-postgres", "olist-minio", "olist-spark", "olist-producer")
foreach ($c in $coreContainers) {
    $exists = podman ps -a --filter "name=^$($c)$" --format "{{.Names}}"
    if ($exists) {
        $status = podman inspect $c --format "{{.State.Status}}" 2>$null
        if ($status -eq "running") {
            Write-OK "$($c) is running"
        } else {
            Write-Err "$($c) is NOT running (Status: $($status))"
        }
    } else {
        Write-Err "$($c) does NOT EXIST"
    }
}

Write-Header "2. ORCHESTRATION CONTAINERS"
$orchContainers = @("olist-airflow-webserver", "olist-airflow-scheduler")
foreach ($c in $orchContainers) {
    $exists = podman ps -a --filter "name=^$($c)$" --format "{{.Names}}"
    if ($exists) {
        $status = podman inspect $c --format "{{.State.Status}}" 2>$null
        if ($status -eq "running") {
            Write-OK "$($c) is running"
        } else {
            Write-Err "$($c) is NOT running (Status: $($status))"
        }
    } else {
        Write-Err "$($c) does NOT EXIST (Needs 'docker compose --profile orchestration up -d')"
    }
}

Write-Header "3. WEB ENDPOINTS ACCESSIBILITY"
$endpoints = @{
    "Schema Registry" = "http://localhost:8081/subjects"
    "MinIO Core API" = "http://localhost:9000/minio/health/live"
    "Airflow Web UI" = "http://localhost:8080/health"
}

foreach ($key in $endpoints.Keys) {
    $url = $endpoints[$key]
    try {
        # Increased timeout for laggy environments
        $timeout = if ($key -eq "Airflow Web UI") { 15 } else { 10 }
        $response = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec $timeout -ErrorAction SilentlyContinue
        if ($response.StatusCode -eq 200) {
            Write-OK "$($key) is ACCESSIBLE ($($url))"
        } else {
            Write-Err "$($key) returned HTTP $($response.StatusCode) ($($url))"
        }
    } catch {
        Write-Err "$($key) is UNACCESSIBLE ($($url))"
    }
}

Write-Header "4. DATA FLOW (POSTGRESQL)"
$OldEAP = $ErrorActionPreference
$ErrorActionPreference = "Continue"
Write-Info "Checking fact_orders count..."
# Capture all output and filter for the numeric part
$pgRaw = podman exec olist-postgres psql -U olist_user -d olist -t -c "SELECT COUNT(*) FROM fact_orders;" 2>$null
$ErrorActionPreference = $OldEAP

# Handle multi-line output by joining and matching
$pgCount = ($pgRaw | Out-String).Trim()
if ($pgCount -match '(\d+)') {
    $count = $matches[1]
    if ([int]$count -gt 0) {
        Write-OK "fact_orders table contains data (Count: $($count))"
    } else {
        Write-Err "fact_orders table is empty (Count: 0)."
    }
} else {
    Write-Err "fact_orders table is inaccessible. (Raw: '$($pgCount)')"
}

Write-Header "5. DATA FLOW (MINIO)"
$OldEAP = $ErrorActionPreference
$ErrorActionPreference = "Continue"
Write-Info "Checking olist-raw bucket for Parquet files..."
# MinIO server container doesn't have 'mc' by default. Use direct 'ls' on the data directory.
$minioFiles = podman exec olist-minio ls /data/olist-raw/orders/ 2>$null
$ErrorActionPreference = $OldEAP

if ($minioFiles) {
    Write-OK "Parquet partitions found in MinIO bucket 'olist-raw'"
} else {
    Write-Err "No files found in MinIO bucket 'olist-raw'"
}

Write-Header "SUMMARY"
Write-Info "End-to-End Pipeline Verification Complete."
