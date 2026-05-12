#Requires -Version 5.1
<#
.SYNOPSIS
    Verification script for Olist Monitoring (Phase 4) and Orchestration (Phase 5)
.DESCRIPTION
    1. Verifies all monitoring containers are running.
    2. Checks Prometheus scrape targets.
    3. Checks Grafana health and Pipeline Dashboard provisioning.
    4. Checks Airflow health and DAG discovery.
    5. Triggers the 'olist_monitoring' DAG (lightweight health-check DAG).
    6. Monitors DAG execution until completion or timeout.
.NOTES
    Run:  .\verify_phase4_5.ps1
    Prereq: docker compose --profile monitoring --profile orchestration up -d
#>

param(
    [int]$TimeoutSec = 15,
    [int]$DagWaitSec = 120
)

$ErrorActionPreference = "Continue"
$ProjectRoot = if ($PSScriptRoot -and (Test-Path $PSScriptRoot)) { $PSScriptRoot }
               elseif ($MyInvocation.MyCommand.Path) { Split-Path -Parent $MyInvocation.MyCommand.Path }
               else { (Get-Location).Path }

# -- Log setup ----------------------------------------------------------------
$LogDir = Join-Path $ProjectRoot "logs"
if (-not (Test-Path $LogDir)) { [System.IO.Directory]::CreateDirectory($LogDir) | Out-Null }
$LogTs   = Get-Date -Format "yyyyMMdd_HHmmss"
$LogFile = Join-Path $LogDir "verify_phase4_5_$($LogTs).log"
[System.IO.File]::WriteAllText($LogFile, "# Phase 4-5 Verification - $LogTs`r`n")

$script:T0     = Get-Date
$script:Issues = New-Object System.Collections.Generic.List[string]

function Log([string]$Msg, [string]$Lvl = "INFO") {
    $e = "{0:F1}" -f ((Get-Date) - $script:T0).TotalSeconds
    $line = "[+$($e)s][$Lvl] $Msg"
    switch ($Lvl) {
        "ERR"  { Write-Host $line -ForegroundColor Red }
        "WARN" { Write-Host $line -ForegroundColor Yellow }
        "OK"   { Write-Host $line -ForegroundColor Green }
        "HDR"  { Write-Host $line -ForegroundColor Cyan }
        default{ Write-Host $line -ForegroundColor Gray }
    }
    [System.IO.File]::AppendAllText($LogFile, "$line`r`n")
}

function Hdr([string]$T) {
    $bar = "=" * [Math]::Max(1, 56 - $T.Length)
    Log "$T $bar" "HDR"
}

function Invoke-Timeout {
    param(
        [string]$Exe,
        [string]$Arguments,
        [int]$Sec = $script:TimeoutSec
    )
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName  = $Exe
    $psi.Arguments = $Arguments
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError  = $true
    $psi.CreateNoWindow = $true
    try {
        $proc = [System.Diagnostics.Process]::Start($psi)
        $stdoutTask = $proc.StandardOutput.ReadToEndAsync()
        $stderrTask = $proc.StandardError.ReadToEndAsync()
        if (-not $proc.WaitForExit($Sec * 1000)) {
            try { $proc.Kill() } catch {}
            return "TIMEOUT($($Sec)s)"
        }
        $stdout = $stdoutTask.GetAwaiter().GetResult()
        $stderr = $stderrTask.GetAwaiter().GetResult()
        return ("$stdout`n$stderr").Trim()
    }
    catch {
        return "ERROR: $($_.Exception.Message)"
    }
}

# Detect runtime
if     (Get-Command podman -ErrorAction SilentlyContinue) { $script:Rt = (Get-Command podman).Source }
elseif (Get-Command docker -ErrorAction SilentlyContinue) { $script:Rt = (Get-Command docker).Source }
else   { Log "No podman/docker in PATH" "ERR"; exit 1 }

$script:TimeoutSec = $TimeoutSec

function Run([string]$CommandArgs, [int]$Sec = $TimeoutSec) {
    return Invoke-Timeout -Exe $script:Rt -Arguments $CommandArgs -Sec $Sec
}

function Exec([string]$Container, [string]$ShellCmd, [int]$Sec = $TimeoutSec) {
    return Invoke-Timeout -Exe $script:Rt -Arguments "exec $Container $ShellCmd" -Sec $Sec
}

# ==============================================================================
Log "========== Phase 4/5 Verification ==========" "HDR"
Log "Runtime: $($script:Rt)"
Log "Log: $LogFile"
Log ""

# ==============================================================================
Hdr "1. MONITORING CONTAINERS"
# ==============================================================================

$monContainers = @("olist-prometheus", "olist-grafana", "olist-alertmanager",
                    "olist-kafka-exporter", "olist-pushgateway", "olist-node-exporter",
                    "olist-loki", "olist-tempo", "olist-alloy")
$orchContainers = @("olist-airflow-webserver", "olist-airflow-scheduler")

$psRaw = Run "ps -a --format {{.Names}}|||{{.Status}}"
$statusMap = @{}
foreach ($line in ($psRaw -split "`n")) {
    $parts = ($line.Trim()) -split '\|\|\|', 2
    if ($parts.Count -ge 2 -and $parts[0].Trim()) {
        $statusMap[$parts[0].Trim()] = $parts[1].Trim()
    }
}

foreach ($n in ($monContainers + $orchContainers)) {
    $st = $statusMap[$n]
    if (-not $st) {
        Log "$n -> MISSING" "ERR"; $script:Issues.Add("$n missing")
    } elseif ($st -match "^Up") {
        Log "$n -> $st" "OK"
    } else {
        Log "$n -> $st" "ERR"; $script:Issues.Add("$n not running: $st")
    }
}

# ==============================================================================
Hdr "2. PROMETHEUS TARGETS"
# ==============================================================================

$promTargets = $null
try {
    $promTargets = Invoke-RestMethod -Uri "http://localhost:9090/api/v1/targets" -TimeoutSec 10
} catch {
    Log "Prometheus API unreachable: $($_.Exception.Message)" "ERR"
    $script:Issues.Add("Prometheus API unreachable")
}

if ($promTargets -and $promTargets.status -eq "success") {
    $active = $promTargets.data.activeTargets
    Log "Active scrape targets: $($active.Count)" "OK"
    foreach ($t in $active) {
        $health = $t.health
        $job = $t.labels.job
        if ($health -eq "up") {
            Log "  $job -> $health" "OK"
        } else {
            Log "  $job -> $health ($($t.lastError))" "WARN"
        }
    }
} elseif ($promTargets) {
    Log "Prometheus returned non-success: $($promTargets.status)" "WARN"
}

# ==============================================================================
Hdr "3. GRAFANA HEALTH AND DASHBOARD"
# ==============================================================================

$gHealth = $null
try {
    $gHealth = Invoke-RestMethod -Uri "http://localhost:3000/api/health" -TimeoutSec 10
} catch {
    Log "Grafana API unreachable: $($_.Exception.Message)" "ERR"
    $script:Issues.Add("Grafana unreachable")
}

if ($gHealth -and $gHealth.database -eq "ok") {
    Log "Grafana health: database=$($gHealth.database)" "OK"
} elseif ($gHealth) {
    Log "Grafana health degraded: $($gHealth | ConvertTo-Json -Compress)" "WARN"
}

# Check provisioned dashboard
$pair = [System.Text.Encoding]::ASCII.GetBytes("admin:admin")
$auth = [Convert]::ToBase64String($pair)
$headers = @{ Authorization = "Basic $auth" }

$dashboards = $null
try {
    $dashboards = Invoke-RestMethod -Uri "http://localhost:3000/api/search?query=Pipeline" -Headers $headers -TimeoutSec 10
} catch {
    Log "Grafana dashboard search failed: $($_.Exception.Message)" "WARN"
}

if ($dashboards -and $dashboards.Count -gt 0) {
    foreach ($d in $dashboards) {
        Log "Dashboard found: '$($d.title)' (uid=$($d.uid))" "OK"
    }
} else {
    Log "No 'Pipeline' dashboards found via search" "WARN"
    $script:Issues.Add("Pipeline dashboard not provisioned")
}

# Also check by known UID
$dbByUid = $null
try {
    $dbByUid = Invoke-RestMethod -Uri "http://localhost:3000/api/dashboards/uid/olist-overview" -Headers $headers -TimeoutSec 10
} catch {}

if ($dbByUid -and $dbByUid.dashboard) {
    $panelCount = $dbByUid.dashboard.panels.Count
    Log "Dashboard 'Olist Pipeline Overview' has $panelCount panel(s)" "OK"
    foreach ($p in $dbByUid.dashboard.panels) {
        Log "  Panel: '$($p.title)' (type=$($p.type))" "INFO"
    }
} else {
    Log "Dashboard uid=olist-overview not found" "WARN"
}

# Check datasources
$datasources = $null
try {
    $datasources = Invoke-RestMethod -Uri "http://localhost:3000/api/datasources" -Headers $headers -TimeoutSec 10
} catch {}

if ($datasources) {
    Log "Grafana datasources:" "INFO"
    foreach ($ds in $datasources) {
        Log "  $($ds.name) (type=$($ds.type), url=$($ds.url))" "OK"
    }
} else {
    Log "Could not list Grafana datasources" "WARN"
}

# ==============================================================================
Hdr "4. AIRFLOW HEALTH"
# ==============================================================================

$aHealth = $null
try {
    $aHealth = Invoke-RestMethod -Uri "http://localhost:8080/health" -TimeoutSec 10
} catch {
    Log "Airflow webserver unreachable: $($_.Exception.Message)" "WARN"
    $script:Issues.Add("Airflow webserver unreachable")
}

if ($aHealth) {
    $dbStatus = $aHealth.metadatabase.status
    $schedStatus = if ($aHealth.scheduler) { $aHealth.scheduler.status } else { "unknown" }
    if ($dbStatus -eq "healthy") {
        Log "Airflow metadatabase: $dbStatus" "OK"
    } else {
        Log "Airflow metadatabase: $dbStatus" "ERR"
        $script:Issues.Add("Airflow metadatabase unhealthy")
    }
    if ($schedStatus -eq "healthy") {
        Log "Airflow scheduler: $schedStatus" "OK"
    } else {
        Log "Airflow scheduler: $schedStatus" "WARN"
    }
}

# ==============================================================================
Hdr "5. AIRFLOW DAG DISCOVERY"
# ==============================================================================

$dagList = Exec "olist-airflow-scheduler" "airflow dags list --output plain" 30
if ($dagList -match "TIMEOUT") {
    Log "DAG list timed out" "ERR"
    $script:Issues.Add("Airflow DAG list timeout")
} elseif ($dagList -match "ERROR" -or $dagList -match "No module") {
    Log "DAG list error: $dagList" "ERR"
    $script:Issues.Add("Airflow DAG list failed")
} else {
    Log "Discovered DAGs:" "INFO"
    foreach ($line in ($dagList -split "`n")) {
        $trimmed = $line.Trim()
        if ($trimmed -and $trimmed -notmatch "^(dag_id|=)" -and $trimmed.Length -gt 2) {
            Log "  $trimmed" "OK"
        }
    }
}

# Check for import errors
$importErrors = Exec "olist-airflow-scheduler" "airflow dags list-import-errors --output plain" 20
if ($importErrors -and $importErrors.Trim().Length -gt 5 -and $importErrors -notmatch "No data found") {
    Log "DAG import errors detected:" "ERR"
    Log "$importErrors" "ERR"
    $script:Issues.Add("DAG import errors")
} else {
    Log "No DAG import errors" "OK"
}

# ==============================================================================
Hdr "6. TRIGGER DAG AND MONITOR"
# ==============================================================================

$DagId = "olist_monitoring"
Log "Triggering DAG: $DagId ..."

Exec "olist-airflow-scheduler" "airflow dags unpause $DagId" 20 | Out-Null
$triggerResult = Exec "olist-airflow-scheduler" "airflow dags trigger $DagId" 20
if ($triggerResult -match "TIMEOUT" -or $triggerResult -match "ERROR" -or $triggerResult -match "not found") {
    Log "Failed to trigger $DagId -- $triggerResult" "ERR"
    $script:Issues.Add("Could not trigger $DagId")
} else {
    Log "Trigger output: $triggerResult" "OK"

    # Poll for completion
    Log "Monitoring execution (up to $($DagWaitSec)s) ..."
    $startWait = Get-Date
    $completed = $false

    while (((Get-Date) - $startWait).TotalSeconds -lt $DagWaitSec) {
        Start-Sleep -Seconds 10

        $runsRaw = Exec "olist-airflow-scheduler" "airflow dags list-runs -d $DagId --output plain --no-backfill" 20
        Log "Runs output: $runsRaw" "INFO"

        if ($runsRaw -match "success") {
            Log "DAG $DagId completed SUCCESSFULLY" "OK"
            $completed = $true
            break
        } elseif ($runsRaw -match "failed") {
            Log "DAG $DagId FAILED" "ERR"
            $script:Issues.Add("DAG $DagId failed")
            $completed = $true
            break
        }
        # Otherwise still running -- keep polling
        $elapsed = "{0:F0}" -f ((Get-Date) - $startWait).TotalSeconds
        Log "Still running ($($elapsed)s elapsed) ..." "INFO"
    }

    if (-not $completed) {
        Log "DAG $DagId did not complete within $($DagWaitSec)s" "WARN"
        $script:Issues.Add("DAG $DagId execution timeout")
    }
}

# ==============================================================================
Hdr "SUMMARY"
# ==============================================================================

$elapsed = "{0:F1}" -f ((Get-Date) - $script:T0).TotalSeconds

if ($script:Issues.Count -eq 0) {
    Log "ALL PHASE 4/5 CHECKS PASSED" "OK"
} else {
    Log "$($script:Issues.Count) issue(s) found:" "WARN"
    $i = 1
    foreach ($iss in $script:Issues) { Log "  $i. $iss" "ERR"; $i++ }
    Log "" "INFO"
    Log "Suggested actions:" "INFO"
    if ($script:Issues -match "missing|not running") {
        Log "  docker compose --profile monitoring --profile orchestration up -d" "INFO"
    }
    if ($script:Issues -match "Airflow") {
        Log "  podman logs olist-airflow-webserver" "INFO"
        Log "  podman logs olist-airflow-scheduler" "INFO"
    }
    if ($script:Issues -match "Grafana|dashboard") {
        Log "  Check: http://localhost:3000 (admin/admin)" "INFO"
    }
    if ($script:Issues -match "Prometheus") {
        Log "  Check: http://localhost:9090/targets" "INFO"
    }
    if ($script:Issues -match "import errors") {
        Log "  podman exec olist-airflow-scheduler airflow dags list-import-errors" "INFO"
    }
}

Log "" "INFO"
Log "Completed in $($elapsed)s" "HDR"
Log "Full log: $LogFile" "HDR"
