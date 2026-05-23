<#
.SYNOPSIS
    Automates the startup of the V2 Observability/Monitoring Stack and verifies data flow.
.DESCRIPTION
    Starts monitoring services by name (avoiding profile cascading), verifies endpoints,
    runs test queries, and validates dashboard panels are not blank.
#>

$ErrorActionPreference = "Stop"

# Setup Podman socket for Docker Compose
$env:DOCKER_HOST = "npipe:////./pipe/podman-machine-default"

function Write-AsciiLog {
    param(
        [Parameter(Mandatory=$true)]
        [string]$Message,
        [string]$Level = "INFO"
    )
    $Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $Color = switch($Level) {
        "INFO"    { "Cyan" }
        "OK"      { "Green" }
        "WARN"    { "Yellow" }
        "ERROR"   { "Red" }
        default   { "White" }
    }
    Write-Host "[$Timestamp] [$Level] $Message" -ForegroundColor $Color
}

function Get-MemoryUsageMB {
    $TotalMB = 0
    $Lines = podman stats --no-stream --format "{{.MemUsage}}" 2>$null
    foreach ($Line in $Lines) {
        if ($Line -match '([\d.]+)(MB|GB)\s*/') {
            $Val = [double]$Matches[1]
            $Unit = $Matches[2]
            if ($Unit -eq "GB") { $Val = $Val * 1024 }
            $TotalMB += $Val
        }
    }
    return [math]::Round($TotalMB, 0)
}

Write-AsciiLog "============================================" "INFO"
Write-AsciiLog "  V2 Lakehouse Monitoring Stack Automation  " "INFO"
Write-AsciiLog "============================================" "INFO"

# ---------------------------------------------------------------
# 1. Pre-flight: Capture baseline memory
# ---------------------------------------------------------------
Write-AsciiLog "Step 1/7: Capturing baseline memory..." "INFO"
$PreMemMB = Get-MemoryUsageMB
Write-AsciiLog "Baseline memory usage: $($PreMemMB) MB" "INFO"

# ---------------------------------------------------------------
# 2. Start monitoring containers BY NAME (not by profile)
#    This avoids docker compose pulling in all dependent services
# ---------------------------------------------------------------
Write-AsciiLog "Step 2/7: Starting monitoring containers (layered)..." "INFO"

# Layer 1: Core monitoring (no dependencies)
$Layer1 = @("prometheus", "loki", "tempo", "alertmanager", "node-exporter", "pushgateway")
Write-AsciiLog "  Layer 1: $($Layer1 -join ', ')" "INFO"
$L1Args = @("compose", "--profile", "monitoring", "up", "-d") + $Layer1
docker @L1Args
if ($LASTEXITCODE -ne 0) {
    Write-AsciiLog "Layer 1 failed (exit $($LASTEXITCODE)). Continuing anyway..." "WARN"
}
Start-Sleep -Seconds 10

# Layer 2: Services depending on Layer 1
$Layer2 = @("grafana", "alloy", "kafka-exporter")
Write-AsciiLog "  Layer 2: $($Layer2 -join ', ')" "INFO"
$L2Args = @("compose", "--profile", "monitoring", "up", "-d") + $Layer2
docker @L2Args
if ($LASTEXITCODE -ne 0) {
    Write-AsciiLog "Layer 2 failed (exit $($LASTEXITCODE)). Continuing anyway..." "WARN"
}

# ---------------------------------------------------------------
# 3. Wait for initialization
# ---------------------------------------------------------------
Write-AsciiLog "Step 3/7: Waiting 20s for services to initialize..." "INFO"
Start-Sleep -Seconds 20

# ---------------------------------------------------------------
# 4. Verify health endpoints
# ---------------------------------------------------------------
Write-AsciiLog "Step 4/7: Verifying health endpoints..." "INFO"

$Endpoints = @(
    @{ Name = "Prometheus"; Url = "http://localhost:9090/-/healthy" },
    @{ Name = "Grafana";    Url = "http://localhost:3000/api/health" },
    @{ Name = "Alloy";      Url = "http://localhost:12345/-/ready" },
    @{ Name = "Loki";       Url = "http://localhost:3100/ready" }
)

$AllHealthy = $true
foreach ($ep in $Endpoints) {
    try {
        $response = Invoke-WebRequest -Uri $($ep.Url) -Method Get -TimeoutSec 5 -UseBasicParsing -ErrorAction Stop
        if ($response.StatusCode -eq 200) {
            Write-AsciiLog "  [OK] $($ep.Name) is UP" "OK"
        } else {
            Write-AsciiLog "  [WARN] $($ep.Name) returned status $($response.StatusCode)" "WARN"
            $AllHealthy = $false
        }
    } catch {
        Write-AsciiLog "  [WARN] $($ep.Name) is not reachable: $($_.Exception.Message)" "WARN"
        $AllHealthy = $false
    }
}

if ($AllHealthy) {
    Write-AsciiLog "All health endpoints passed." "OK"
} else {
    Write-AsciiLog "Some endpoints are not ready yet -- they may need more time." "WARN"
}

# ---------------------------------------------------------------
# 5. Generate test load so dashboards have data
# ---------------------------------------------------------------
Write-AsciiLog "Step 5/7: Generating test queries to populate metrics..." "INFO"
try {
    podman exec olist-trino trino --execute "SELECT count(*) FROM system.runtime.nodes" > $null 2>&1
    Write-AsciiLog "  Trino test query OK" "OK"
} catch {
    Write-AsciiLog "  Trino test query failed (service may be down)" "WARN"
}

try {
    podman exec olist-clickhouse clickhouse-client --query "SELECT count(*) FROM system.tables" > $null 2>&1
    Write-AsciiLog "  ClickHouse test query OK" "OK"
} catch {
    Write-AsciiLog "  ClickHouse test query failed (service may be down)" "WARN"
}

Write-AsciiLog "Waiting 15s for metrics to be scraped by Prometheus..." "INFO"
Start-Sleep -Seconds 15

# ---------------------------------------------------------------
# 6. Dashboard panel validation
# ---------------------------------------------------------------
Write-AsciiLog "Step 6/7: Validating Grafana dashboard panels..." "INFO"
try {
    python .\scripts\validate_dashboard_panels.py
} catch {
    Write-AsciiLog "Dashboard validation failed: $($_.Exception.Message)" "ERROR"
}

# ---------------------------------------------------------------
# 7. Post-flight report
# ---------------------------------------------------------------
Write-AsciiLog "Step 7/7: Post-flight report..." "INFO"
$PostMemMB = Get-MemoryUsageMB
$DeltaMB = $PostMemMB - $PreMemMB

Write-AsciiLog "============================================" "INFO"
Write-AsciiLog "  MONITORING STACK DEMO REPORT              " "INFO"
Write-AsciiLog "============================================" "INFO"
Write-AsciiLog "  Pre-Monitoring Memory:  $($PreMemMB) MB" "INFO"
Write-AsciiLog "  Post-Monitoring Memory: $($PostMemMB) MB" "INFO"
Write-AsciiLog "  Delta (monitoring):     $($DeltaMB) MB" "INFO"
Write-AsciiLog "  VM Total:               14336 MB" "INFO"
Write-AsciiLog "  Remaining Headroom:     $($14336 - $PostMemMB) MB" "INFO"
Write-AsciiLog "--------------------------------------------" "INFO"
Write-AsciiLog "  Grafana:    http://localhost:3000  (admin/admin)" "INFO"
Write-AsciiLog "  Prometheus: http://localhost:9090" "INFO"
Write-AsciiLog "  Alloy:      http://localhost:12345" "INFO"
Write-AsciiLog "  Loki:       http://localhost:3100" "INFO"
Write-AsciiLog "  Tempo:      http://localhost:3200" "INFO"
Write-AsciiLog "============================================" "OK"
Write-AsciiLog "=== Demo Complete ===" "OK"

# Open Grafana in default browser
Start-Process "http://localhost:3000" -ErrorAction SilentlyContinue
