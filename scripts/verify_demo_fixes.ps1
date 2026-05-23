<#
.SYNOPSIS
    Verifies if the issues encountered during the monitoring demo have been fixed.
.DESCRIPTION
    Checks Loki health, Trino CLI JMX port conflicts, and Prometheus metric availability.
    This script DOES NOT apply fixes; it only gathers logs and checks status.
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

Write-AsciiLog "=== Checking Monitoring Demo Issues ===" "INFO"

# 1. Check Loki
Write-AsciiLog "1. Checking Loki Status & Logs..." "INFO"
$lokiStatus = podman inspect -f '{{.State.Status}}' olist-loki 2>$null
Write-AsciiLog "Loki container status: $lokiStatus" "INFO"

try {
    $lokiHealth = Invoke-WebRequest -Uri "http://localhost:3100/ready" -Method Get -TimeoutSec 3 -UseBasicParsing -ErrorAction Stop
    Write-AsciiLog "Loki /ready endpoint: HTTP $($lokiHealth.StatusCode)" "OK"
} catch {
    Write-AsciiLog "Loki /ready endpoint failed: $($_.Exception.Message)" "ERROR"
}

Write-AsciiLog "Recent Loki Logs (tail 10):" "INFO"
$oldErr = $ErrorActionPreference
$ErrorActionPreference = "Continue"
podman logs --tail 10 olist-loki 2>&1 | ForEach-Object { Write-AsciiLog "  $_" "INFO" }
$ErrorActionPreference = $oldErr


# 2. Check Trino JMX Port Conflict
Write-AsciiLog "`n2. Checking Trino CLI Execution..." "INFO"
Write-AsciiLog "Running Trino query with JAVA_TOOL_OPTIONS='' to bypass JMX port 9099 conflict..." "INFO"
try {
    $oldErr = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    $trinoOut = podman exec -e JAVA_TOOL_OPTIONS="" olist-trino trino --execute "SELECT count(*) FROM system.runtime.nodes" 2>&1
    $ErrorActionPreference = $oldErr
    if ($trinoOut -match "Exception" -or $trinoOut -match "Error") {
        Write-AsciiLog "Trino query still failed:" "ERROR"
        Write-AsciiLog "  $trinoOut" "ERROR"
    } else {
        Write-AsciiLog "Trino query succeeded! Output: $trinoOut" "OK"
    }
} catch {
    Write-AsciiLog "Failed to execute Trino command: $($_.Exception.Message)" "ERROR"
}


# 3. Check Missing Prometheus Metrics
Write-AsciiLog "`n3. Checking Missing Prometheus Metrics..." "INFO"

$MetricsToCheck = @(
    "mongodb_mongod_op_counters_repl_total",
    "podman_container_cpu_seconds_total",
    "podman_container_memory_usage_bytes",
    "trino_execution_QueryManager_RunningQueries",
    "flink_taskmanager_job_task_checkpointAlignmentTime",
    "kestra_execution_running_count"
)

foreach ($metric in $MetricsToCheck) {
    try {
        $url = "http://localhost:9090/api/v1/query?query=$metric"
        $response = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 3 -ErrorAction Stop
        $json = $response.Content | ConvertFrom-Json
        
        if ($json.status -eq "success" -and $json.data.result.Count -gt 0) {
            Write-AsciiLog "Metric '$metric' is PRESENT ($($json.data.result.Count) series found)" "OK"
        } else {
            Write-AsciiLog "Metric '$metric' is MISSING (No data returned)" "ERROR"
        }
    } catch {
        Write-AsciiLog "Failed to query Prometheus for '$metric': $($_.Exception.Message)" "ERROR"
    }
}

# 4. Check Alloy scrape targets
Write-AsciiLog "`n4. Checking Alloy Scrape Targets for errors..." "INFO"
try {
    $alloyTargets = Invoke-WebRequest -Uri "http://localhost:12345/api/v0/component/prometheus.scrape.trino" -UseBasicParsing -TimeoutSec 3 -ErrorAction Stop
    Write-AsciiLog "Alloy Trino Scrape info retrieved." "OK"
    # Just printing a summary of logs if possible
} catch {
    Write-AsciiLog "Could not get Alloy target info." "WARN"
}
Write-AsciiLog "Recent Alloy Logs (tail 10):" "INFO"
$oldErr = $ErrorActionPreference
$ErrorActionPreference = "Continue"
podman logs --tail 10 olist-alloy 2>&1 | ForEach-Object { Write-AsciiLog "  $_" "INFO" }
$ErrorActionPreference = $oldErr

Write-AsciiLog "`n=== Check Complete ===" "INFO"
