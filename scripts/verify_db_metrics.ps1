<#
.SYNOPSIS
    Verify Alloy Database Exporters and MinIO Scraping
.DESCRIPTION
    Queries Prometheus to ensure that metrics from Postgres, SQL Server, 
    MongoDB, and MinIO are actively being pushed by Alloy.
#>

$ErrorActionPreference = "Continue"

function Check-PrometheusMetric {
    param([string]$Query, [string]$Label)
    
    try {
        $encodedQuery = [uri]::EscapeDataString($Query)
        $url = "http://localhost:9090/api/v1/query?query=$($encodedQuery)"
        $response = Invoke-WebRequest -Uri $url -UseBasicParsing -ErrorAction Stop
        $json = $response.Content | ConvertFrom-Json
        
        if ($json.status -eq "success" -and $json.data.result.Count -gt 0) {
            $val = $json.data.result[0].value[1]
            Write-Host "  [PASS] $($Label) -> FOUND (Value: $($val))" -ForegroundColor Green
            return $true
        } else {
            Write-Host "  [FAIL] $($Label) -> NO DATA" -ForegroundColor Red
            return $false
        }
    } catch {
        Write-Host "  [FAIL] $($Label) -> ERROR ($($_.Exception.Message))" -ForegroundColor Red
        return $false
    }
}

Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "  VERIFYING DATABASE METRICS IN PROMETHEUS" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""

Write-Host "1. PostgreSQL Metrics" -ForegroundColor Gray
Check-PrometheusMetric -Query "pg_stat_activity_count" -Label "Active Connections" | Out-Null
Check-PrometheusMetric -Query "pg_database_size_bytes" -Label "Database Size" | Out-Null
Write-Host ""

Write-Host "2. MongoDB Metrics" -ForegroundColor Gray
Check-PrometheusMetric -Query "mongodb_connections" -Label "Active Connections" | Out-Null
Check-PrometheusMetric -Query "mongodb_dbstats_dataSize" -Label "Storage Size" | Out-Null
Write-Host ""

Write-Host "3. SQL Server Metrics" -ForegroundColor Gray
Check-PrometheusMetric -Query "mssql_batch_requests_total" -Label "Batch Requests" | Out-Null
Check-PrometheusMetric -Query "mssql_buffer_cache_hit_ratio" -Label "Buffer Cache Hit Ratio" | Out-Null
Write-Host ""

Write-Host "4. MinIO Metrics" -ForegroundColor Gray
Check-PrometheusMetric -Query "minio_cluster_capacity_raw_free_bytes" -Label "Raw Free Capacity" | Out-Null
Check-PrometheusMetric -Query "minio_audit_total_messages" -Label "Audit Total Messages" | Out-Null
Write-Host ""

Write-Host "5. Prometheus Health" -ForegroundColor Gray
$targets = Invoke-WebRequest -Uri "http://localhost:9090/api/v1/targets" -UseBasicParsing | ConvertFrom-Json
$active = $targets.data.activeTargets.Count
Write-Host "  [INFO] Prometheus is scraping $($active) internal targets." -ForegroundColor Yellow
Write-Host ""
Write-Host "============================================================" -ForegroundColor Cyan
