<#
.SYNOPSIS
    Phase 4 LGTM Functional Testing -- Automated Startup + Validation
.DESCRIPTION
    Starts core + monitoring containers in layers, then runs a 5-phase
    functional test of the LGTM observability stack (Prometheus, Grafana,
    Loki, Tempo, Alloy, Alertmanager).
.NOTES
    ASCII-only. No Unicode decorators.
    Uses $($var) subexpression syntax per Scripting Rule #2.
#>

param(
    [switch]$SkipStartup,
    [switch]$Verbose
)

$ErrorActionPreference = "Continue"
$env:DOCKER_HOST = "npipe:////./pipe/podman-machine-default"

# -- Globals --
$PassCount = 0
$FailCount = 0
$WarnCount = 0
$Results = @()

function Write-Phase {
    param([string]$Phase, [string]$Message)
    Write-Host ""
    Write-Host "===== [$($Phase)] $($Message) =====" -ForegroundColor Cyan
    Write-Host ""
}

function Write-Check {
    param([string]$Name, [string]$Status, [string]$Detail)
    $color = switch ($Status) {
        "PASS" { "Green" }
        "FAIL" { "Red" }
        "WARN" { "Yellow" }
        "INFO" { "Gray" }
        default { "White" }
    }
    Write-Host "  [$($Status)] $($Name)" -ForegroundColor $color
    if ($Detail -and $Verbose) {
        Write-Host "         $($Detail)" -ForegroundColor DarkGray
    }
    $script:Results += [PSCustomObject]@{
        Phase  = $Phase
        Check  = $Name
        Status = $Status
        Detail = $Detail
    }
    switch ($Status) {
        "PASS" { $script:PassCount++ }
        "FAIL" { $script:FailCount++ }
        "WARN" { $script:WarnCount++ }
    }
}

function Test-HttpEndpoint {
    param(
        [string]$Url,
        [string]$Label,
        [int]$TimeoutSec = 10,
        [string]$ExpectedContent = "",
        [hashtable]$Headers = @{}
    )
    try {
        $params = @{
            Uri            = $Url
            TimeoutSec     = $TimeoutSec
            UseBasicParsing = $true
            ErrorAction    = "Stop"
        }
        if ($Headers.Count -gt 0) {
            $params["Headers"] = $Headers
        }
        $response = Invoke-WebRequest @params
        $body = $response.Content
        $code = $response.StatusCode

        if ($code -eq 200) {
            if ($ExpectedContent -and $body -notlike "*$($ExpectedContent)*") {
                Write-Check -Name $Label -Status "WARN" -Detail "HTTP 200 but content mismatch. Expected: $($ExpectedContent)"
                return $body
            }
            Write-Check -Name $Label -Status "PASS" -Detail "HTTP $($code)"
            return $body
        } else {
            Write-Check -Name $Label -Status "FAIL" -Detail "HTTP $($code)"
            return $null
        }
    } catch {
        Write-Check -Name $Label -Status "FAIL" -Detail "$($_.Exception.Message)"
        return $null
    }
}

function Wait-ContainerHealthy {
    param([string]$ContainerName, [int]$MaxRetries = 30)
    $retry = 0
    while ($retry -lt $MaxRetries) {
        $status = podman inspect $ContainerName --format "{{.State.Health.Status}}" 2>$null
        if ($status -eq "healthy") {
            Write-Host "    -> $($ContainerName) is HEALTHY" -ForegroundColor Green
            return $true
        }
        $runState = podman inspect $ContainerName --format "{{.State.Status}}" 2>$null
        if ($runState -eq "running") {
            # Running but no healthcheck defined -- that is OK
            $hasHealth = podman inspect $ContainerName --format "{{.Config.Healthcheck}}" 2>$null
            if (-not $hasHealth -or $hasHealth -eq "<nil>" -or $hasHealth -eq "") {
                Write-Host "    -> $($ContainerName) is RUNNING (no healthcheck)" -ForegroundColor Green
                return $true
            }
        }
        Start-Sleep -Seconds 5
        $retry++
    }
    Write-Host "    -> $($ContainerName) TIMEOUT after $($MaxRetries) retries" -ForegroundColor Red
    return $false
}

# ============================================================================
#  STARTUP (unless -SkipStartup)
# ============================================================================

if (-not $SkipStartup) {
    Write-Phase -Phase "STARTUP" -Message "Starting Core + Monitoring (Layered)"

    # Layer 1: Core databases and messaging
    Write-Host "[1/4] Starting Core Databases and Kafka..." -ForegroundColor Gray
    podman compose up -d postgres sqlserver mongodb kafka minio 2>&1 | Out-Null
    Write-Host "  Waiting for core health checks (up to 150s)..." -ForegroundColor Gray

    $coreContainers = @("olist-postgres", "olist-kafka", "olist-minio", "olist-sqlserver", "olist-mongodb")
    foreach ($c in $coreContainers) {
        Wait-ContainerHealthy -ContainerName $c -MaxRetries 30
    }

    # Layer 2: Init scripts and Schema Registry
    Write-Host ""
    Write-Host "[2/4] Starting Schema Registry and Init Containers..." -ForegroundColor Gray
    podman compose up -d schema-registry kafka-init sqlserver-init mongodb-init minio-init mongo-express 2>&1 | Out-Null
    Start-Sleep -Seconds 15

    # Layer 3: Spark and Producer
    Write-Host ""
    Write-Host "[3/4] Starting Spark and Producer..." -ForegroundColor Gray
    podman compose up -d spark producer 2>&1 | Out-Null
    Start-Sleep -Seconds 15

    # Layer 4: Monitoring stack
    Write-Host ""
    Write-Host "[4/4] Starting Monitoring Stack (LGTM)..." -ForegroundColor Gray
    podman compose --profile monitoring up -d 2>&1 | Out-Null
    Write-Host "  Waiting 45s for monitoring services to initialize..." -ForegroundColor Gray
    Start-Sleep -Seconds 45

    Write-Phase -Phase "STARTUP" -Message "Startup Complete"
}

# ============================================================================
#  RAM SNAPSHOT
# ============================================================================

Write-Phase -Phase "RAM" -Message "Container Memory Usage"

$statsRaw = podman stats --no-stream --format "{{.Name}}|||{{.MemUsage}}|||{{.CPUPerc}}" 2>$null
if ($statsRaw) {
    Write-Host "  Container                    Memory         CPU" -ForegroundColor White
    Write-Host "  ---------                    ------         ---" -ForegroundColor DarkGray
    foreach ($line in $statsRaw) {
        $parts = ($line.Trim()) -split '\|\|\|', 3
        if ($parts.Count -ge 3) {
            $name = $parts[0].PadRight(30)
            $mem  = $parts[1].Trim().PadRight(14)
            $cpu  = $parts[2].Trim()
            Write-Host "  $($name) $($mem) $($cpu)" -ForegroundColor Gray
        }
    }
} else {
    Write-Host "  [WARN] Could not retrieve container stats" -ForegroundColor Yellow
}

# ============================================================================
#  CONTAINER STATUS
# ============================================================================

Write-Phase -Phase "CONTAINERS" -Message "Container Health Overview"

$psRaw = podman ps -a --format "{{.Names}}|||{{.Status}}" 2>$null
$runningCount = 0
$exitedCount = 0
$errorCount = 0
if ($psRaw) {
    foreach ($line in $psRaw) {
        $parts = ($line.Trim()) -split '\|\|\|', 2
        if ($parts.Count -ge 2) {
            $cName = $parts[0].Trim()
            $cStatus = $parts[1].Trim()
            # Skip init containers (expected to exit)
            if ($cName -match "init|buildx") { continue }
            if ($cStatus -match "Up|running") {
                $runningCount++
            } elseif ($cStatus -match "Exited \(0\)") {
                $exitedCount++
            } else {
                $errorCount++
                Write-Host "  [!] $($cName): $($cStatus)" -ForegroundColor Red
            }
        }
    }
}
Write-Check -Name "Running containers" -Status $(if ($runningCount -ge 18) {"PASS"} else {"WARN"}) -Detail "$($runningCount) running, $($exitedCount) exited(0), $($errorCount) errors"

# ============================================================================
#  PHASE 1: METRICS PIPELINE
# ============================================================================

$Phase = "METRICS"
Write-Phase -Phase $Phase -Message "Phase 1 -- Prometheus + Grafana Metrics"

# 1a. Prometheus health
Test-HttpEndpoint -Url "http://localhost:9090/-/healthy" -Label "Prometheus health" -ExpectedContent "Healthy" | Out-Null

# 1b. Prometheus scrape targets
$targetsRaw = Test-HttpEndpoint -Url "http://localhost:9090/api/v1/targets" -Label "Prometheus targets API"
if ($targetsRaw) {
    try {
        $targetsJson = $targetsRaw | ConvertFrom-Json
        $activeTargets = $targetsJson.data.activeTargets
        $upCount = ($activeTargets | Where-Object { $_.health -eq "up" }).Count
        $totalCount = $activeTargets.Count
        Write-Check -Name "Scrape targets UP" -Status $(if ($upCount -ge 3) {"PASS"} else {"WARN"}) -Detail "$($upCount) of $($totalCount) targets are UP"

        foreach ($t in $activeTargets) {
            $job = $t.labels.job
            $health = $t.health
            $color = if ($health -eq "up") { "Green" } else { "Red" }
            Write-Host "    - $($job): $($health)" -ForegroundColor $color
        }
    } catch {
        Write-Check -Name "Scrape targets parse" -Status "FAIL" -Detail "Could not parse targets JSON"
    }
}

# 1c. Prometheus query: up
$upRaw = Test-HttpEndpoint -Url "http://localhost:9090/api/v1/query?query=up" -Label "Prometheus query (up)"
if ($upRaw) {
    try {
        $upJson = $upRaw | ConvertFrom-Json
        $resultCount = $upJson.data.result.Count
        Write-Check -Name "Metric results for 'up'" -Status $(if ($resultCount -gt 0) {"PASS"} else {"WARN"}) -Detail "$($resultCount) time series returned"
    } catch {
        Write-Check -Name "Metric results parse" -Status "FAIL" -Detail "Could not parse query JSON"
    }
}

# 1d. Grafana health (retry up to 60s -- Grafana is slow to boot)
$grafanaReady = $false
for ($gi = 0; $gi -lt 12; $gi++) {
    try {
        $gRes = Invoke-WebRequest -Uri "http://localhost:3000/api/health" -TimeoutSec 5 -UseBasicParsing -ErrorAction Stop
        if ($gRes.StatusCode -eq 200) {
            $grafanaReady = $true
            break
        }
    } catch {
        Start-Sleep -Seconds 5
    }
}
if ($grafanaReady) {
    Write-Check -Name "Grafana health" -Status "PASS" -Detail "HTTP 200"
} else {
    Write-Check -Name "Grafana health" -Status "FAIL" -Detail "Grafana not responding after 60s"
}

# 1e. Grafana datasources
$authHeader = @{ Authorization = "Basic " + [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("admin:admin")) }
$dsRaw = Test-HttpEndpoint -Url "http://localhost:3000/api/datasources" -Label "Grafana datasources" -Headers $authHeader
if ($dsRaw) {
    try {
        $dsList = $dsRaw | ConvertFrom-Json
        $dsCount = $dsList.Count
        Write-Check -Name "Datasource count" -Status $(if ($dsCount -ge 3) {"PASS"} else {"WARN"}) -Detail "$($dsCount) datasources provisioned"
        foreach ($ds in $dsList) {
            Write-Host "    - $($ds.name) ($($ds.type))" -ForegroundColor Gray
        }
    } catch {
        Write-Check -Name "Datasources parse" -Status "FAIL" -Detail "Could not parse datasources JSON"
    }
}

# ============================================================================
#  PHASE 2: LOGS PIPELINE (Alloy -> Loki -> Grafana)
# ============================================================================

$Phase = "LOGS"
Write-Phase -Phase $Phase -Message "Phase 2 -- Alloy -> Loki Logs Pipeline"

# 2a. Loki readiness (Loki 3.x may return just 200 without body text 'ready')
try {
    $lokiReady = Invoke-WebRequest -Uri "http://localhost:3100/ready" -TimeoutSec 10 -UseBasicParsing -ErrorAction Stop
    if ($lokiReady.StatusCode -eq 200) {
        Write-Check -Name "Loki readiness" -Status "PASS" -Detail "HTTP $($lokiReady.StatusCode)"
    } else {
        Write-Check -Name "Loki readiness" -Status "FAIL" -Detail "HTTP $($lokiReady.StatusCode)"
    }
} catch {
    Write-Check -Name "Loki readiness" -Status "FAIL" -Detail "$($_.Exception.Message)"
}

# 2b. Alloy readiness
Test-HttpEndpoint -Url "http://localhost:12345/-/ready" -Label "Alloy readiness" | Out-Null

# 2c. Alloy Docker socket check
Write-Host "  Checking Alloy Docker socket access..." -ForegroundColor Gray
$socketCheck = podman exec olist-alloy ls -la /var/run/docker.sock 2>&1
if ($socketCheck -match "docker.sock") {
    Write-Check -Name "Alloy Docker socket" -Status "PASS" -Detail "Socket found at /var/run/docker.sock"
} else {
    Write-Check -Name "Alloy Docker socket" -Status "WARN" -Detail "Socket NOT found -- log collection may fail. Consider Podman socket workaround."
}

# 2d. Query Loki for container logs
$lokiQuery = [uri]::EscapeDataString('{job=~".+"}')
$lokiUrl = "http://localhost:3100/loki/api/v1/query?query=$($lokiQuery)&limit=5"
$lokiRaw = Test-HttpEndpoint -Url $lokiUrl -Label "Loki log query"
if ($lokiRaw) {
    try {
        $lokiJson = $lokiRaw | ConvertFrom-Json
        $streamCount = 0
        if ($lokiJson.data.result) {
            $streamCount = $lokiJson.data.result.Count
        }
        Write-Check -Name "Loki log streams" -Status $(if ($streamCount -gt 0) {"PASS"} else {"WARN"}) -Detail "$($streamCount) streams returned"
    } catch {
        Write-Check -Name "Loki log parse" -Status "FAIL" -Detail "Could not parse Loki response"
    }
}

# 2e. Try alternative Loki query if first returned 0
if ($streamCount -eq 0) {
    $lokiQuery2 = [uri]::EscapeDataString('{container=~".+"}')
    $lokiUrl2 = "http://localhost:3100/loki/api/v1/query?query=$($lokiQuery2)&limit=5"
    $lokiRaw2 = Test-HttpEndpoint -Url $lokiUrl2 -Label "Loki container query (fallback)"
    if ($lokiRaw2) {
        try {
            $lokiJson2 = $lokiRaw2 | ConvertFrom-Json
            $streamCount2 = 0
            if ($lokiJson2.data.result) {
                $streamCount2 = $lokiJson2.data.result.Count
            }
            Write-Check -Name "Loki container streams" -Status $(if ($streamCount2 -gt 0) {"PASS"} else {"WARN"}) -Detail "$($streamCount2) streams returned"
        } catch {
            Write-Check -Name "Loki container parse" -Status "FAIL" -Detail "Could not parse fallback response"
        }
    }
}

# ============================================================================
#  PHASE 3: TRACES PIPELINE (OTLP -> Tempo -> Grafana)
# ============================================================================

$Phase = "TRACES"
Write-Phase -Phase $Phase -Message "Phase 3 -- OTLP -> Tempo Traces Pipeline"

# 3a. Tempo readiness (Tempo may return 200 with empty body or non-standard text)
try {
    $tempoReady = Invoke-WebRequest -Uri "http://localhost:3200/ready" -TimeoutSec 10 -UseBasicParsing -ErrorAction Stop
    if ($tempoReady.StatusCode -eq 200) {
        Write-Check -Name "Tempo readiness" -Status "PASS" -Detail "HTTP $($tempoReady.StatusCode)"
    } else {
        Write-Check -Name "Tempo readiness" -Status "FAIL" -Detail "HTTP $($tempoReady.StatusCode)"
    }
} catch {
    Write-Check -Name "Tempo readiness" -Status "FAIL" -Detail "$($_.Exception.Message)"
}

# 3b. Tempo echo (sanity check)
Test-HttpEndpoint -Url "http://localhost:3200/api/echo" -Label "Tempo echo API" | Out-Null

# 3c. Tempo search (may be empty -- no instrumented apps)
$tempoRaw = Test-HttpEndpoint -Url "http://localhost:3200/api/search?limit=5" -Label "Tempo trace search"
if ($tempoRaw) {
    try {
        $tempoJson = $tempoRaw | ConvertFrom-Json
        $traceCount = 0
        if ($tempoJson.traces) {
            $traceCount = $tempoJson.traces.Count
        }
        Write-Check -Name "Tempo traces found" -Status $(if ($traceCount -gt 0) {"PASS"} else {"INFO"}) -Detail "$($traceCount) traces (0 expected -- no instrumented apps)"
    } catch {
        Write-Check -Name "Tempo traces parse" -Status "WARN" -Detail "Could not parse search response"
    }
}

# 3d. Grafana Tempo datasource reachability
if ($grafanaReady) {
    # Look up Tempo datasource UID dynamically
    try {
        $dsLookup = Invoke-WebRequest -Uri "http://localhost:3000/api/datasources" -Headers $authHeader -TimeoutSec 10 -UseBasicParsing -ErrorAction Stop
        $dsAll = $dsLookup.Content | ConvertFrom-Json
        $tempoDs = $dsAll | Where-Object { $_.type -eq "tempo" } | Select-Object -First 1
        if ($tempoDs) {
            $tempoUid = $tempoDs.uid
            $tempoProxyUrl = "http://localhost:3000/api/datasources/proxy/uid/$($tempoUid)/api/echo"
            Test-HttpEndpoint -Url $tempoProxyUrl -Label "Grafana -> Tempo proxy" -Headers $authHeader | Out-Null
        } else {
            Write-Check -Name "Grafana -> Tempo proxy" -Status "WARN" -Detail "No Tempo datasource found in Grafana"
        }
    } catch {
        Write-Check -Name "Grafana -> Tempo proxy" -Status "FAIL" -Detail "$($_.Exception.Message)"
    }
} else {
    Write-Check -Name "Grafana -> Tempo proxy" -Status "FAIL" -Detail "Grafana not available -- skipped"
}

# ============================================================================
#  PHASE 4: ALERTING PIPELINE
# ============================================================================

$Phase = "ALERTING"
Write-Phase -Phase $Phase -Message "Phase 4 -- Alertmanager + Prometheus Rules"

# 4a. Alertmanager health
Test-HttpEndpoint -Url "http://localhost:9093/-/healthy" -Label "Alertmanager health" | Out-Null

# 4b. Prometheus rules
$rulesRaw = Test-HttpEndpoint -Url "http://localhost:9090/api/v1/rules?type=alert" -Label "Prometheus alert rules API"
if ($rulesRaw) {
    try {
        $rulesJson = $rulesRaw | ConvertFrom-Json
        $groups = $rulesJson.data.groups
        $ruleCount = 0
        foreach ($g in $groups) {
            $ruleCount += $g.rules.Count
            foreach ($r in $g.rules) {
                $state = $r.state
                $color = switch ($state) {
                    "inactive" { "Green" }
                    "pending"  { "Yellow" }
                    "firing"   { "Red" }
                    default    { "Gray" }
                }
                Write-Host "    - $($r.name): $($state)" -ForegroundColor $color
            }
        }
        Write-Check -Name "Alert rules loaded" -Status $(if ($ruleCount -ge 4) {"PASS"} else {"WARN"}) -Detail "$($ruleCount) rules across $($groups.Count) groups"
    } catch {
        Write-Check -Name "Alert rules parse" -Status "FAIL" -Detail "Could not parse rules JSON"
    }
}

# 4c. Active alerts
$alertsRaw = Test-HttpEndpoint -Url "http://localhost:9093/api/v2/alerts" -Label "Alertmanager active alerts"
if ($alertsRaw) {
    try {
        $alertsList = $alertsRaw | ConvertFrom-Json
        $alertCount = $alertsList.Count
        Write-Check -Name "Active alerts" -Status "INFO" -Detail "$($alertCount) alerts currently active"
    } catch {
        Write-Check -Name "Active alerts parse" -Status "WARN" -Detail "Could not parse alerts response"
    }
}

# ============================================================================
#  PHASE 5: CONTAINER LOGS REVIEW
# ============================================================================

$Phase = "LOGS-REVIEW"
Write-Phase -Phase $Phase -Message "Phase 5 -- Container Error Log Scan"

$monitoringContainers = @(
    "olist-prometheus",
    "olist-grafana",
    "olist-alertmanager",
    "olist-loki",
    "olist-tempo",
    "olist-alloy"
)

foreach ($mc in $monitoringContainers) {
    $logs = podman logs --tail 50 $mc 2>&1
    $errorLines = $logs | Select-String -Pattern "(?i)error|fatal|panic|exception" | Select-Object -First 5
    if ($errorLines.Count -gt 0) {
        Write-Check -Name "$($mc) error scan" -Status "WARN" -Detail "$($errorLines.Count) error lines found"
        foreach ($el in $errorLines) {
            Write-Host "      $($el.Line)" -ForegroundColor DarkYellow
        }
    } else {
        Write-Check -Name "$($mc) error scan" -Status "PASS" -Detail "No errors in last 50 log lines"
    }
}

# Also check Spark logs
$sparkLogs = podman logs --tail 50 olist-spark 2>&1
$sparkErrors = $sparkLogs | Select-String -Pattern "(?i)error|fatal|exception" | Select-Object -First 3
if ($sparkErrors.Count -gt 0) {
    Write-Check -Name "olist-spark error scan" -Status "WARN" -Detail "$($sparkErrors.Count) error lines found"
} else {
    Write-Check -Name "olist-spark error scan" -Status "PASS" -Detail "No errors in last 50 log lines"
}

# ============================================================================
#  FINAL SUMMARY
# ============================================================================

Write-Host ""
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "  PHASE 4 LGTM FUNCTIONAL TEST -- SUMMARY" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "  PASS:  $($PassCount)" -ForegroundColor Green
Write-Host "  WARN:  $($WarnCount)" -ForegroundColor Yellow
Write-Host "  FAIL:  $($FailCount)" -ForegroundColor Red
Write-Host ""

if ($FailCount -eq 0 -and $WarnCount -eq 0) {
    Write-Host "  RESULT: ALL CHECKS PASSED" -ForegroundColor Green
} elseif ($FailCount -eq 0) {
    Write-Host "  RESULT: PASSED WITH WARNINGS" -ForegroundColor Yellow
} else {
    Write-Host "  RESULT: FAILURES DETECTED" -ForegroundColor Red
}

Write-Host ""
Write-Host "============================================================" -ForegroundColor Cyan

# Save results to log
$logPath = Join-Path $PSScriptRoot "..\logs\phase4_lgtm_test_$(Get-Date -Format 'yyyyMMdd_HHmmss').log"
$logDir = Split-Path $logPath -Parent
if (-not (Test-Path $logDir)) { New-Item -Path $logDir -ItemType Directory -Force | Out-Null }

$Results | Format-Table -AutoSize | Out-String | Set-Content -Path $logPath -Encoding UTF8
Write-Host "  Results saved to: $($logPath)" -ForegroundColor Gray
Write-Host ""
