<#
.SYNOPSIS
    Phase 6 (V2 Federated Lakehouse) Verification Script
.DESCRIPTION
    Checks the health of the Lakehouse stack and verifies Trino federation.
#>

$ErrorActionPreference = "Stop"

# Use Podman pipe
$env:DOCKER_HOST = "npipe:////./pipe/podman-machine-default"

function Write-Header {
    param([string]$Text)
    Write-Host "`n[HDR] ========== $Text ==========" -ForegroundColor Cyan
}

function Write-OK {
    param([string]$Text)
    Write-Host "[OK] $Text" -ForegroundColor Green
}

function Write-Info {
    param([string]$Text)
    Write-Host "[INFO] $Text" -ForegroundColor Gray
}

function Write-Err {
    param([string]$Text)
    Write-Host "[ERR] $Text" -ForegroundColor Red
}

Write-Header "1. LAKEHOUSE CONTAINERS"
$containers = @("olist-trino", "olist-clickhouse", "olist-iceberg-rest", "olist-kestra", "olist-peerdb", "olist-flink")
foreach ($c in $containers) {
    # Check if container exists first to avoid native error spam
    $exists = podman ps -a --filter "name=^$c$" --format "{{.Names}}"
    if ($exists) {
        $status = podman inspect $c --format "{{.State.Status}}" 2>$null
        if ($status -eq "running") {
            Write-OK "$c is running"
        } else {
            Write-Err "$c is NOT running (Status: $status)"
        }
    } else {
        Write-Err "$c does NOT EXIST (Needs 'docker compose --profile lakehouse up -d')"
    }
}

Write-Header "2. TRINO FEDERATION"
# Wait for Trino to be ready
Write-Info "Waiting for Trino to initialize catalogs (30s)..."
Start-Sleep -Seconds 30

$OldEAP = $ErrorActionPreference
$ErrorActionPreference = "Continue"
# Execute Trino command and capture only stdout. Redirect stderr (2) to $null to avoid NativeCommandError.
$catalogs = podman exec olist-trino trino --execute "SHOW CATALOGS;" --output-format CSV 2>$null
$ErrorActionPreference = $OldEAP
if ($null -eq $catalogs) {
    Write-Err "Could not connect to Trino or SHOW CATALOGS returned empty."
} else {
    Write-OK "Discovered Trino catalogs:"
    $catalogs | ForEach-Object { Write-Info "  - $_" }
    
    if ($catalogs -contains '"postgresql"') { Write-OK "PostgreSQL catalog confirmed" } else { Write-Err "PostgreSQL catalog MISSING" }
    if ($catalogs -contains '"clickhouse"') { Write-OK "ClickHouse catalog confirmed" } else { Write-Err "ClickHouse catalog MISSING" }
    if ($catalogs -contains '"iceberg"') { Write-OK "Iceberg catalog confirmed" } else { Write-Err "Iceberg catalog MISSING" }
}

Write-Header "3. DATA ACCESSIBILITY"
Write-Info "Testing query on PostgreSQL via Trino..."
$OldEAP = $ErrorActionPreference
$ErrorActionPreference = "Continue"
$pg_test = podman exec olist-trino trino --execute "SELECT count(*) FROM postgresql.public.fact_orders;" --output-format CSV 2>$null
$ErrorActionPreference = $OldEAP
if ($pg_test) {
    Write-OK "Successfully queried PostgreSQL through Trino (Count: $pg_test)"
} else {
    Write-Err "Failed to query PostgreSQL through Trino."
}

Write-Header "SUMMARY"
Write-Info "Phase 6 Verification Complete."
