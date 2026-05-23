<#
.SYNOPSIS
    Investigates why V2 metrics (Podman, Trino, Flink, Kestra) are missing in Grafana.
.DESCRIPTION
    1. Checks if the exporters are actually responding and outputting metrics directly.
    2. Checks if Alloy is successfully scraping them.
#>

$ErrorActionPreference = "Stop"

function Write-AsciiLog {
    param([string]$Message, [string]$Level = "INFO")
    $Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $Color = switch($Level) {
        "INFO"  { "Cyan" }
        "OK"    { "Green" }
        "WARN"  { "Yellow" }
        "ERROR" { "Red" }
        default { "White" }
    }
    Write-Host "[$Timestamp] [$Level] $Message" -ForegroundColor $Color
}

function Check-Endpoint {
    param([string]$Name, [string]$Url, [string]$GrepPattern)
    Write-AsciiLog "Testing $Name Exporter ($Url) ..." "INFO"
    try {
        $response = Invoke-WebRequest -Uri $Url -UseBasicParsing -TimeoutSec 5 -ErrorAction Stop
        $matches = ($response.Content -split "`n") -match $GrepPattern
        if ($matches.Count -gt 0) {
            Write-AsciiLog "  [OK] Endpoint is UP and emitting matching metrics! (Found $($matches.Count) lines)" "OK"
            # Print the first matching line for proof
            Write-AsciiLog "  Sample: $($matches[0])" "INFO"
        } else {
            Write-AsciiLog "  [WARN] Endpoint is UP but did NOT emit any metrics matching '$GrepPattern'" "WARN"
        }
    } catch {
        Write-AsciiLog "  [ERROR] Endpoint Unreachable: $($_.Exception.Message)" "ERROR"
    }
}

Write-AsciiLog "=== V2 Metrics Investigation ===" "INFO"

# 1. Test Exporters directly
Write-AsciiLog "`n--- 1. Testing Raw Exporter Endpoints ---" "INFO"

# Podman Exporter (Port 9882)
Check-Endpoint -Name "Podman Exporter" -Url "http://localhost:9882/metrics" -GrepPattern "podman_container"

# Trino JMX Exporter (Port 5556)
Check-Endpoint -Name "Trino JMX" -Url "http://localhost:5556/metrics" -GrepPattern "trino"

# Flink Metrics (Port 9249)
Check-Endpoint -Name "Flink" -Url "http://localhost:9249/metrics" -GrepPattern "flink"

# Kestra Metrics (Port 8081)
Check-Endpoint -Name "Kestra" -Url "http://localhost:8081/prometheus" -GrepPattern "kestra"

# 2. Test Alloy Scrape Targets
Write-AsciiLog "`n--- 2. Checking Alloy Scraper Health ---" "INFO"
try {
    $targets = Invoke-WebRequest -Uri "http://localhost:12345/api/v0/component/prometheus.scrape.podman_exporter" -UseBasicParsing -TimeoutSec 3 -ErrorAction Stop
    $json = $targets.Content | ConvertFrom-Json
    Write-AsciiLog "Alloy 'podman_exporter' target status: $($json.health.state)" "INFO"
    if ($json.health.message) { Write-AsciiLog "  Message: $($json.health.message)" "WARN" }
} catch {
    Write-AsciiLog "Could not reach Alloy UI to check podman_exporter target." "WARN"
}

try {
    $targets = Invoke-WebRequest -Uri "http://localhost:12345/api/v0/component/prometheus.scrape.trino" -UseBasicParsing -TimeoutSec 3 -ErrorAction Stop
    $json = $targets.Content | ConvertFrom-Json
    Write-AsciiLog "Alloy 'trino' target status: $($json.health.state)" "INFO"
    if ($json.health.message) { Write-AsciiLog "  Message: $($json.health.message)" "WARN" }
} catch {
    Write-AsciiLog "Could not reach Alloy UI to check trino target." "WARN"
}

Write-AsciiLog "`n=== Investigation Complete ===" "INFO"
