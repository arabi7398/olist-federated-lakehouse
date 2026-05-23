param()

$env:DOCKER_HOST = "npipe:////./pipe/podman-machine-default"
$ErrorActionPreference = "Continue"

Function Write-Log {
    param([string]$Message, [string]$Type = "INFO")
    $Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $LogMessage = "[$Timestamp] [$Type] $Message"
    switch ($Type) {
        "ERROR" { Write-Host $LogMessage -ForegroundColor Red }
        "WARN"  { Write-Host $LogMessage -ForegroundColor Yellow }
        "OK"    { Write-Host $LogMessage -ForegroundColor Green }
        "STEP"  { Write-Host "`n=== $Message ===" -ForegroundColor Cyan }
        default { Write-Host $LogMessage }
    }
}

Write-Log "V2 Lakehouse Health and OOM Verification" "STEP"

$V2Services = @(
    "olist-clickhouse",
    "olist-trino",
    "olist-iceberg-rest",
    "olist-flink",
    "olist-kestra",
    "olist-dbt",
    "olist-peerdb",
    "olist-trino-jmx",
    "olist-podman-exporter"
)

# 1. Container Status & OOM Check
Write-Log "Checking Container Status and OOM events" "STEP"

$TotalMemMB = 0
foreach ($Svc in $V2Services) {
    $Inspect = podman inspect $Svc 2>$null
    if (-not $Inspect) {
        Write-Log "Container $($Svc) not found." "ERROR"
        continue
    }
    
    try {
        $Json = $Inspect | ConvertFrom-Json
        $State = $Json[0].State
        
        $Status = $State.Status
        $OOMKilled = $State.OOMKilled
        $ExitCode = $State.ExitCode
        
        if ($Status -eq "running") {
            # Check Memory
            $Stats = podman stats --no-stream --format "{{.MemUsage}}" $Svc 2>$null
            $MemStr = if ($Stats) { $Stats.Trim() } else { "N/A" }
            
            Write-Log "$($Svc) is RUNNING | Mem: $($MemStr)" "OK"
            
            # Try to parse MemStr to MB
            if ($MemStr -match '([0-9.]+)\s*MB') { $TotalMemMB += [double]$Matches[1] }
            elseif ($MemStr -match '([0-9.]+)\s*GB') { $TotalMemMB += [double]$Matches[1] * 1024 }
            elseif ($MemStr -match '([0-9.]+)\s*kB') { $TotalMemMB += [double]$Matches[1] / 1024 }
        } else {
            if ($OOMKilled -eq $true -or $ExitCode -eq 137) {
                Write-Log "$($Svc) is $($Status) | ExitCode: $($ExitCode) | OOMKilled: YES" "ERROR"
            } else {
                Write-Log "$($Svc) is $($Status) | ExitCode: $($ExitCode)" "WARN"
            }
        }
    } catch {
        Write-Log "Failed to parse inspect data for $($Svc)" "ERROR"
    }
}

Write-Log "Total estimated memory for V2 services: $([math]::Round($TotalMemMB, 0)) MB" "INFO"

# 2. Log Verification
Write-Log "Checking Container Logs for Errors/Exceptions" "STEP"

foreach ($Svc in $V2Services) {
    $Logs = podman logs --tail 100 $Svc 2>&1
    if (-not $Logs) { continue }
    
    $ErrorLines = @()
    foreach ($Line in $Logs) {
        if ($Line -match "(?i)(error|exception|oom|out of memory|killed|failed)") {
            $ErrorLines += $Line
        }
    }
    
    if ($ErrorLines.Count -gt 0) {
        Write-Log "$($Svc) has $($ErrorLines.Count) suspicious log entries in the last 100 lines:" "WARN"
        for ($i = 0; $i -lt [math]::Min(3, $ErrorLines.Count); $i++) {
            Write-Log "  -> $($ErrorLines[$i])" "INFO"
        }
        if ($ErrorLines.Count -gt 3) {
            Write-Log "  -> (...and $($ErrorLines.Count - 3) more)" "INFO"
        }
    } else {
        Write-Log "$($Svc) logs look clean (no obvious errors in last 100 lines)." "OK"
    }
}

# 3. Metrics Endpoints
Write-Log "Checking Metrics Endpoints" "STEP"

# Clickhouse
Write-Log "Testing ClickHouse metrics via olist-trino-jmx..." "INFO"
$ChMetrics = podman exec olist-trino-jmx curl -s http://clickhouse:9363/metrics 2>$null
if ($ChMetrics -match "ClickHouseProfileEvents") {
    Write-Log "ClickHouse metrics OK" "OK"
} else {
    Write-Log "ClickHouse metrics FAILED" "ERROR"
}

# Flink
Write-Log "Testing Flink metrics via olist-trino-jmx..." "INFO"
$FlinkMetrics = podman exec olist-trino-jmx curl -s http://flink:9249/metrics 2>$null
if ($FlinkMetrics -match "flink") {
    Write-Log "Flink metrics OK" "OK"
} else {
    Write-Log "Flink metrics FAILED" "ERROR"
}

# Kestra
Write-Log "Testing Kestra metrics via olist-trino-jmx..." "INFO"
$KestraMetrics = podman exec olist-trino-jmx curl -s http://kestra:8081/prometheus 2>$null
if ($KestraMetrics -match "jvm_memory" -or $KestraMetrics -match "kestra" -or $KestraMetrics -match "HELP") {
    Write-Log "Kestra metrics OK" "OK"
} else {
    Write-Log "Kestra metrics FAILED" "ERROR"
}

# Trino JMX
Write-Log "Testing Trino JMX metrics via olist-trino-jmx..." "INFO"
$TrinoMetrics = podman exec olist-trino-jmx curl -s http://localhost:5556/metrics 2>$null
if ($TrinoMetrics -match "java_lang") {
    Write-Log "Trino JMX metrics OK" "OK"
} else {
    Write-Log "Trino JMX metrics FAILED" "ERROR"
}

Write-Log "Verification Complete." "STEP"
