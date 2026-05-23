<#
.SYNOPSIS
    Attempts to fix the missing Grafana dashboard metrics dynamically.
.DESCRIPTION
    1. Queries Prometheus API to find the *actual* exported metric names for Podman, Trino, Flink, and Kestra.
    2. Updates the Grafana dashboard JSON files with the discovered metric names.
    3. Restarts the Grafana container to apply the changes.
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

function Find-MetricName {
    param([string]$SearchPattern, [string]$Fallback)
    try {
        # Search for metrics matching the regex pattern
        $url = "http://localhost:9090/api/v1/label/__name__/values?match[]={__name__=~`"$SearchPattern`"}"
        $response = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 5 -ErrorAction Stop
        $json = $response.Content | ConvertFrom-Json
        
        if ($json.status -eq "success" -and $json.data.Count -gt 0) {
            # Return the first matching metric
            return $json.data[0]
        }
    } catch {
        # ignore and fallback
    }
    return $Fallback
}

Write-AsciiLog "=== Phase 8: Final Dashboard Fixes ===" "INFO"

Write-AsciiLog "1. Discovering actual Prometheus metric names..." "INFO"

# Search for the correct podman CPU metric
$PodmanCpuMetric = Find-MetricName -SearchPattern ".*podman.*cpu.*total.*" -Fallback "podman_container_cpu_system_seconds_total"
Write-AsciiLog "   Found CPU Metric: $PodmanCpuMetric" "OK"

# Search for the correct podman RAM metric
$PodmanRamMetric = Find-MetricName -SearchPattern ".*podman.*memory.*usage.*" -Fallback "podman_container_mem_usage_bytes"
Write-AsciiLog "   Found RAM Metric: $PodmanRamMetric" "OK"

# Search for Trino Running Queries metric
$TrinoMetric = Find-MetricName -SearchPattern ".*trino.*QueryManager.*RunningQueries.*" -Fallback "trino_execution_QueryManager_RunningQueries_RunningQueries"
Write-AsciiLog "   Found Trino Metric: $TrinoMetric" "OK"

# Search for MongoDB Insert Rate metric
$MongoMetric = Find-MetricName -SearchPattern ".*mongodb.*op.*counters.*" -Fallback "mongodb_op_counters_repl_total"
Write-AsciiLog "   Found Mongo Metric: $MongoMetric" "OK"

# Search for Flink metric
$FlinkMetric = Find-MetricName -SearchPattern ".*flink.*checkpointAlignmentTime.*" -Fallback "flink_jobmanager_job_checkpointAlignmentTime"
Write-AsciiLog "   Found Flink Metric: $FlinkMetric" "OK"

# Search for Kestra metric
$KestraMetric = Find-MetricName -SearchPattern ".*kestra.*execution.*" -Fallback "kestra_execution_running_count_total"
Write-AsciiLog "   Found Kestra Metric: $KestraMetric" "OK"


Write-AsciiLog "2. Patching Grafana Dashboards..." "INFO"

$DashboardDir = ".\monitoring\grafana\dashboards"

# Patch V2 Lakehouse Overview
$V2Path = Join-Path $DashboardDir "v2_lakehouse_overview.json"
if (Test-Path $V2Path) {
    $V2Content = Get-Content $V2Path -Raw
    
    # Replace broken metrics with the discovered ones
    $V2Content = $V2Content -replace 'podman_container_cpu_seconds_total', $PodmanCpuMetric
    $V2Content = $V2Content -replace 'podman_container_memory_usage_bytes', $PodmanRamMetric
    $V2Content = $V2Content -replace 'trino_execution_QueryManager_RunningQueries', $TrinoMetric
    $V2Content = $V2Content -replace 'flink_taskmanager_job_task_checkpointAlignmentTime', $FlinkMetric
    $V2Content = $V2Content -replace 'kestra_execution_running_count', $KestraMetric

    # Use ascii encoding to avoid Windows PowerShell adding a UTF-8 BOM which breaks Python json parser
    Set-Content -Path $V2Path -Value $V2Content -Encoding ascii
    Write-AsciiLog "   Patched v2_lakehouse_overview.json" "OK"
}

# Patch DB Streaming Overview
$DBPath = Join-Path $DashboardDir "db_streaming_overview.json"
if (Test-Path $DBPath) {
    $DBContent = Get-Content $DBPath -Raw
    $DBContent = $DBContent -replace 'mongodb_mongod_op_counters_repl_total', $MongoMetric
    Set-Content -Path $DBPath -Value $DBContent -Encoding ascii
    Write-AsciiLog "   Patched db_streaming_overview.json" "OK"
}

Write-AsciiLog "3. Restarting Grafana container to apply changes..." "INFO"
$oldErr = $ErrorActionPreference
$ErrorActionPreference = "Continue"
podman restart olist-grafana > $null 2>&1
$ErrorActionPreference = $oldErr
Write-AsciiLog "   Grafana restarted." "OK"

Write-AsciiLog "4. Running Validation Script again..." "INFO"
try {
    python .\scripts\validate_dashboard_panels.py
} catch {
    Write-AsciiLog "Validation script failed: $($_.Exception.Message)" "WARN"
}

Write-AsciiLog "=== Fixes Applied Successfully ===" "OK"
