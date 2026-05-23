param()

$env:DOCKER_HOST = "npipe:////./pipe/podman-machine-default"
$ErrorActionPreference = "Continue"
$LogFile = "v2_startup.log"
$ErrorLogFile = "v2_startup_error.log"
$ScriptStart = Get-Date

# -- Logging ------------------------------------------------------------------
Function Write-AsciiLog {
    param([string]$Message, [string]$Type = "INFO")
    $Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $Elapsed = "{0:mm\:ss}" -f ((Get-Date) - $ScriptStart)
    $LogMessage = "[$Timestamp] [+$Elapsed] [$Type] $Message"
    switch ($Type) {
        "ERROR" {
            Write-Host $LogMessage -ForegroundColor Red
            Add-Content -Path $ErrorLogFile -Value $LogMessage -Encoding ascii
        }
        "WARN" {
            Write-Host $LogMessage -ForegroundColor Yellow
            Add-Content -Path $LogFile -Value $LogMessage -Encoding ascii
        }
        "OK" {
            Write-Host $LogMessage -ForegroundColor Green
            Add-Content -Path $LogFile -Value $LogMessage -Encoding ascii
        }
        "STEP" {
            Write-Host $LogMessage -ForegroundColor Cyan
            Add-Content -Path $LogFile -Value $LogMessage -Encoding ascii
        }
        default {
            Write-Host $LogMessage
            Add-Content -Path $LogFile -Value $LogMessage -Encoding ascii
        }
    }
}

Function Write-StepBanner {
    param([int]$StepNum, [string]$Title)
    $Banner = "--- Step $StepNum : $Title ---"
    Write-AsciiLog "" "STEP"
    Write-AsciiLog $Banner "STEP"
}

Function Get-MemorySnapshot {
    param([string]$Label)
    $Stats = podman stats --no-stream --format "{{.Name}}|||{{.MemUsage}}" 2>$null
    $TotalMB = 0
    $Count = 0
    foreach ($Line in $Stats) {
        if ([string]::IsNullOrWhiteSpace($Line)) { continue }
        $Parts = ($Line.Trim()) -split '\|\|\|', 2
        if ($Parts.Count -ge 2) {
            $MemField = ($Parts[1].Trim()) -split '/', 2
            $UsedStr = $MemField[0].Trim()
            if ($UsedStr -match '([0-9.]+)\s*MB') { $TotalMB += [double]$Matches[1] }
            elseif ($UsedStr -match '([0-9.]+)\s*GB') { $TotalMB += [double]$Matches[1] * 1024 }
            elseif ($UsedStr -match '([0-9.]+)\s*kB') { $TotalMB += [double]$Matches[1] / 1024 }
            $Count++
        }
    }
    $TotalGB = [math]::Round($TotalMB / 1024, 2)
    Write-AsciiLog "[$Label] $Count containers using $($([math]::Round($TotalMB, 0)))MB (~$($TotalGB)GB) RAM" "INFO"
    return $TotalMB
}

Function Test-ContainerHealth {
    param([string]$Name)
    $IsRunning = (podman inspect --format="{{.State.Running}}" $Name 2>$null)
    $Status = (podman inspect --format="{{.State.Status}}" $Name 2>$null)
    $MemUsage = (podman stats --no-stream --format="{{.MemUsage}}" $Name 2>$null)
    $Uptime = (podman inspect --format="{{.State.StartedAt}}" $Name 2>$null)

    $UptimeStr = ""
    if ($Uptime) {
        try {
            $StartedAt = [datetime]::Parse($Uptime)
            $Up = (Get-Date) - $StartedAt
            $UptimeStr = "{0}m{1}s" -f [math]::Floor($Up.TotalMinutes), $Up.Seconds
        } catch {
            $UptimeStr = "unknown"
        }
    }

    $MemStr = if ($MemUsage) { $MemUsage.Trim() } else { "N/A" }

    return @{
        Running = ($IsRunning -eq "true")
        Status  = $Status
        Memory  = $MemStr
        Uptime  = $UptimeStr
    }
}

# -- Begin --------------------------------------------------------------------
Write-AsciiLog "================================================================" "STEP"
Write-AsciiLog "  V2 Lakehouse Startup Sequence" "STEP"
Write-AsciiLog "  Started: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" "STEP"
Write-AsciiLog "================================================================" "STEP"

# -- Step 1: Memory snapshot --------------------------------------------------
Write-StepBanner 1 "Pre-flight memory snapshot"
$MemBefore = Get-MemorySnapshot "BEFORE"

# -- Step 2: Drain V1 heavy components ----------------------------------------
Write-StepBanner 2 "Draining V1 heavy components to free RAM"

$DrainTargets = @(
    @{ Name = "olist-spark";              Timeout = 30; Reason = "micro-batch drain" },
    @{ Name = "olist-producer";           Timeout = 10; Reason = "producer shutdown" },
    @{ Name = "olist-airflow-webserver";   Timeout = 10; Reason = "Airflow webserver" },
    @{ Name = "olist-airflow-scheduler";   Timeout = 10; Reason = "Airflow scheduler" },
    @{ Name = "olist-airflow-init";        Timeout = 10; Reason = "Airflow init" }
)

foreach ($Target in $DrainTargets) {
    $N = $Target.Name
    $IsUp = (podman inspect --format="{{.State.Running}}" $N 2>$null)
    if ($IsUp -eq "true") {
        $StepStart = Get-Date
        Write-AsciiLog "Stopping $N (timeout $($Target.Timeout)s -- $($Target.Reason))..." "INFO"
        podman stop -t $Target.Timeout $N 2>$null | Out-Null
        $Dur = [math]::Round(((Get-Date) - $StepStart).TotalSeconds, 1)
        Write-AsciiLog "Stopped $N in $($Dur)s" "OK"
    } else {
        Write-AsciiLog "$N already stopped -- skipping" "INFO"
    }
}

# -- Step 3: Verify core data stores ------------------------------------------
Write-StepBanner 3 "Verifying core data stores are healthy"

$CoreServices = @("olist-postgres", "olist-sqlserver", "olist-mongodb", "olist-kafka", "olist-minio")
$CoreFailed = $false
foreach ($Db in $CoreServices) {
    $Health = Test-ContainerHealth $Db
    if ($Health.Running) {
        Write-AsciiLog "[OK] $Db -- running (mem: $($Health.Memory), up: $($Health.Uptime))" "OK"
    } else {
        Write-AsciiLog "[FAIL] $Db is not running (status: $($Health.Status)). Start V1 core layer first." "ERROR"
        $CoreFailed = $true
    }
}
if ($CoreFailed) {
    Write-AsciiLog "Aborting -- one or more core services are down." "ERROR"
    exit 1
}

# -- Step 4: Start monitoring exporter ----------------------------------------
Write-StepBanner 4 "Starting monitoring exporter (profile: monitoring)"

$StepStart = Get-Date
docker compose --profile monitoring up -d podman-exporter 2>&1 | ForEach-Object {
    Write-AsciiLog "  compose> $_" "INFO"
}
$Dur = [math]::Round(((Get-Date) - $StepStart).TotalSeconds, 1)
if ($LASTEXITCODE -ne 0) {
    Write-AsciiLog "podman-exporter failed to start ($($Dur)s) -- check image availability." "ERROR"
} else {
    Write-AsciiLog "podman-exporter started ($($Dur)s)" "OK"
}

# -- Step 5: Start V2 lakehouse services --------------------------------------
Write-StepBanner 5 "Starting V2 Lakehouse services (profile: lakehouse)"

$LakehouseServices = @("clickhouse", "trino", "peerdb", "flink", "iceberg-rest", "kestra", "dbt", "trino-jmx-exporter")
Write-AsciiLog "Services: $($LakehouseServices -join ', ')" "INFO"

$StepStart = Get-Date
docker compose --profile lakehouse up -d $LakehouseServices 2>&1 | ForEach-Object {
    Write-AsciiLog "  compose> $_" "INFO"
}
$Dur = [math]::Round(((Get-Date) - $StepStart).TotalSeconds, 1)
if ($LASTEXITCODE -ne 0) {
    Write-AsciiLog "Some V2 services failed to start ($($Dur)s) -- check docker compose logs." "ERROR"
} else {
    Write-AsciiLog "All V2 compose services started ($($Dur)s)" "OK"
}

# -- Step 6: Wait for initialization ------------------------------------------
Write-StepBanner 6 "Waiting 25s for services to initialize"

for ($i = 25; $i -gt 0; $i -= 5) {
    Write-AsciiLog "  ... $i seconds remaining" "INFO"
    Start-Sleep -Seconds 5
}

# -- Step 7: Container health verification ------------------------------------
Write-StepBanner 7 "Verifying V2 container health"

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

$PassCount = 0
$FailCount = 0
$Results = @()

foreach ($Svc in $V2Services) {
    $Health = Test-ContainerHealth $Svc
    if ($Health.Running) {
        Write-AsciiLog "[OK]   $Svc -- mem: $($Health.Memory), up: $($Health.Uptime)" "OK"
        $PassCount++
        $Results += @{ Name = $Svc; Status = "Running"; Memory = $Health.Memory }
    } else {
        Write-AsciiLog "[FAIL] $Svc -- status: $($Health.Status)" "ERROR"
        $FailCount++
        $Results += @{ Name = $Svc; Status = $Health.Status; Memory = "N/A" }
    }
}

# -- Step 8: Post-flight memory snapshot --------------------------------------
Write-StepBanner 8 "Post-flight memory snapshot"
$MemAfter = Get-MemorySnapshot "AFTER"
$MemDelta = [math]::Round($MemAfter - $MemBefore, 0)
$DeltaSign = if ($MemDelta -ge 0) { "+" } else { "" }
Write-AsciiLog "Memory delta: $($DeltaSign)$($MemDelta)MB from pre-flight baseline" "INFO"

# -- Summary ------------------------------------------------------------------
$TotalDur = [math]::Round(((Get-Date) - $ScriptStart).TotalSeconds, 1)

Write-AsciiLog "" "STEP"
Write-AsciiLog "================================================================" "STEP"
Write-AsciiLog "  SUMMARY" "STEP"
Write-AsciiLog "================================================================" "STEP"
Write-AsciiLog "  Total elapsed:  $($TotalDur)s" "INFO"
Write-AsciiLog "  Containers OK:  $PassCount / $($V2Services.Count)" "INFO"
Write-AsciiLog "  Containers BAD: $FailCount / $($V2Services.Count)" "INFO"

if ($FailCount -eq 0) {
    Write-AsciiLog "  Result: ALL V2 SERVICES HEALTHY" "OK"
} else {
    Write-AsciiLog "  Result: $FailCount SERVICE(S) FAILED -- check error log" "ERROR"
}

Write-AsciiLog "" "STEP"
Write-AsciiLog "  Next steps:" "INFO"
Write-AsciiLog "    1. Run 'podman stats --no-stream' to verify memory budget" "INFO"
Write-AsciiLog "    2. Open Grafana at http://localhost:3000 -> V2 Lakehouse Overview" "INFO"
Write-AsciiLog "    3. Run post-flight endpoint checks (Trino :8084, Kestra :8085, Flink :8088)" "INFO"
Write-AsciiLog "================================================================" "STEP"
