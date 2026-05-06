#Requires -Version 5.1
<#
.SYNOPSIS
    Olist Data Pipeline     Full Stack Diagnostics (timeout-safe)
.DESCRIPTION
    Every external command has a hard 15s timeout via [System.Diagnostics.Process].
    If Podman/Docker engine is unresponsive, the script detects it in <15s and exits
    with remediation steps instead of hanging forever.
.NOTES
    Run:   .\diagnostics.ps1
    Tail:  Get-Content .\logs\diagnostics_*.log -Wait -Tail 50
#>

param(
    [int]$TimeoutSec = 15   # Per-command timeout
)

$ErrorActionPreference = "Continue"

#        Path resolution (works for -File, dot-source, and interactive)                                  
$ProjectRoot = if ($PSScriptRoot -and (Test-Path $PSScriptRoot)) { $PSScriptRoot }
               elseif ($MyInvocation.MyCommand.Path) { Split-Path -Parent $MyInvocation.MyCommand.Path }
               else { (Get-Location).Path }

#        Log setup     create immediately so user can tail                                                                               
$LogDir  = Join-Path $ProjectRoot "logs"
if (-not (Test-Path $LogDir)) {
    [System.IO.Directory]::CreateDirectory($LogDir) | Out-Null
}
$LogTs   = Get-Date -Format "yyyyMMdd_HHmmss"
$LogFile = Join-Path $LogDir "diagnostics_$LogTs.log"
[System.IO.File]::WriteAllText($LogFile, "# Olist Diagnostics - $LogTs`r`n")

#        Helpers                                                                                                                                                                                                       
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
    $bar = [string]::new([char]0x2500, [Math]::Max(1, 56 - $T.Length))
    Log "$T $bar" "HDR"
}

function Invoke-Timeout {
    <#
    .SYNOPSIS  Run an external command with a hard kill timeout.
    .DESCRIPTION
        Uses [System.Diagnostics.Process] so we can call Kill() if it exceeds $Sec.
        Returns stdout+stderr as a string, or "TIMEOUT(<n>s)" / "ERROR: ...".
    #>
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
        # Read async to avoid deadlock on large output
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

# Shorthand wrappers
$script:TimeoutSec = $TimeoutSec
$script:Rt = $null

function Run([string]$Args, [int]$Sec = $TimeoutSec) {
    return Invoke-Timeout -Exe $script:Rt -Arguments $Args -Sec $Sec
}

function Exec([string]$Container, [string]$ShellCmd, [int]$Sec = $TimeoutSec) {
    return Invoke-Timeout -Exe $script:Rt -Arguments "exec $Container sh -c `"$ShellCmd`"" -Sec $Sec
}

#        Start                                                                                                                                                                                                             
Log "========== Olist Pipeline Diagnostics ==========" "HDR"
Log "Project : $ProjectRoot"
Log "Log file: $LogFile"
Log "Timeout : ${TimeoutSec}s per command"

#        Detect runtime                                                                                                                                                                                  
if     (Get-Command podman -ErrorAction SilentlyContinue) { $script:Rt = "podman" }
elseif (Get-Command docker -ErrorAction SilentlyContinue) { $script:Rt = "docker" }
else   { Log "No podman/docker in PATH" "ERR"; exit 1 }
Log "Runtime : $($script:Rt)"

#                                                                                                                                                                                                                                        
Hdr "0. ENGINE LIVENESS"
#                                                                                                                                                                                                                                        

$verResult = Run "version" 12
if ($verResult -match "TIMEOUT") {
    Log "Engine UNRESPONSIVE     '$($script:Rt) version' timed out after 12s" "ERR"
    Log "" "INFO"
    Log "This means the container engine (Podman/Docker) is hung." "ERR"
    Log "Most common fix on Windows:" "INFO"
    Log "  1.  wsl --shutdown" "INFO"
    Log "  2.  podman machine start" "INFO"
    Log "  3.  Re-run this script" "INFO"
    Log "" "INFO"
    Log "If that doesn't work, try:" "INFO"
    Log "  podman machine stop" "INFO"
    Log "  podman machine rm podman-machine-default" "INFO"
    Log "  podman machine init --cpus 4 --memory 8192" "INFO"
    Log "  podman machine start" "INFO"
    Log "ABORTED     engine not responding." "ERR"
    exit 1
}
elseif ($verResult -match "ERROR") {
    Log "Engine error: $verResult" "ERR"
    exit 1
}
else {
    $shortVer = ($verResult -split "`n" | Select-Object -First 2) -join " / "
    Log "Engine OK: $shortVer" "OK"
}

#                                                                                                                                                                                                                                        
Hdr "1. MACHINE STATUS"
#                                                                                                                                                                                                                                        

if ($script:Rt -eq "podman") {
    $ml = Run "machine list"
    Log "$ml"
    if ($ml -match "Currently running" -or $ml -match "\*") {
        Log "Podman machine running" "OK"
    } else {
        Log "Podman machine may be stopped" "WARN"
        $script:Issues.Add("Podman machine not running")
    }
    # Resources
    $info = Run "info --format {{.Host.CPUs}},{{.Host.MemTotal}}"
    Log "Resources: $info"
}

#                                                                                                                                                                                                                                        
Hdr "2. CONTAINERS"
#                                                                                                                                                                                                                                        

# Single ps call     parse once
$psRaw = Run "ps -a --format {{.Names}}|||{{.Status}}"
Log "Raw container list:`n$psRaw"

$statusMap = @{}
foreach ($line in ($psRaw -split "`n")) {
    $parts = ($line.Trim()) -split '\|\|\|', 2
    if ($parts.Count -ge 2 -and $parts[0].Trim()) {
        $statusMap[$parts[0].Trim()] = $parts[1].Trim()
    }
}

$core = @("olist-kafka","olist-schema-registry","olist-sqlserver","olist-mongodb",
          "olist-postgres","olist-minio","olist-spark","olist-producer","olist-mongo-express")
$init = @("olist-kafka-init","olist-sqlserver-init","olist-mongodb-init","olist-minio-init")

foreach ($n in ($core + $init)) {
    $st = $statusMap[$n]
    $isInit = $init -contains $n
    if (-not $st) {
        if ($isInit) { Log "$n     not created yet" "WARN" }
        else         { Log "$n     MISSING" "ERR"; $script:Issues.Add("$n missing") }
    }
    elseif ($st -match "^Up") {
        if ($st -match "unhealthy")  { Log "$n     $st" "WARN"; $script:Issues.Add("$n unhealthy") }
        else                          { Log "$n     $st" "OK" }
    }
    elseif ($st -match "^Exited") {
        if ($isInit -and $st -match "\(0\)") { Log "$n     $st  (init OK)" "OK" }
        else { Log "$n     $st" "ERR"; $script:Issues.Add("$n exited: $st") }
    }
    else { Log "$n     $st" "WARN" }
}

# Helper: is container up?
function IsUp([string]$n) { $statusMap[$n] -match "^Up" }

#                                                                                                                                                                                                                                        
Hdr "3. KAFKA TOPICS"
#                                                                                                                                                                                                                                        

if (IsUp "olist-kafka") {
    $topics = Exec "olist-kafka" "kafka-topics --list --bootstrap-server localhost:9092" 20
    Log "Topics:`n$topics"
    foreach ($t in @("olist.orders","olist.orders.dlq")) {
        if ($topics -match [regex]::Escape($t)) { Log "$t    " "OK" }
        else { Log "$t MISSING" "ERR"; $script:Issues.Add("topic $t missing") }
    }
    $offsets = Exec "olist-kafka" "kafka-run-class kafka.tools.GetOffsetShell --broker-list localhost:9092 --topic olist.orders --time -1" 20
    Log "Offsets: $offsets"
} else { Log "Kafka not running     skipped" "ERR"; $script:Issues.Add("Kafka down") }

#                                                                                                                                                                                                                                        
Hdr "4. SCHEMA REGISTRY"
#                                                                                                                                                                                                                                        

if (IsUp "olist-schema-registry") {
    $sr = Exec "olist-schema-registry" "curl -sf http://localhost:8081/subjects"
    Log "Subjects: $sr" "OK"
} else { Log "Schema Registry down" "WARN"; $script:Issues.Add("Schema Registry down") }

#                                                                                                                                                                                                                                        
Hdr "5. SQL SERVER"
#                                                                                                                                                                                                                                        

if (IsUp "olist-sqlserver") {
    $sq = Exec "olist-sqlserver" "/opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -P 'YourStrong!Passw0rd' -No -Q \`"SELECT 'customers',COUNT(*) FROM olist.dbo.customers UNION ALL SELECT 'sellers',COUNT(*) FROM olist.dbo.sellers\`"" 20
    Log "SQL Server:`n$sq"
    if ($sq -match "customers") { Log "Tables have data" "OK" }
    else { Log "May be empty or missing" "WARN"; $script:Issues.Add("SQL Server data issue") }
} else { Log "SQL Server down" "ERR"; $script:Issues.Add("SQL Server down") }

#                                                                                                                                                                                                                                        
Hdr "6. MONGODB"
#                                                                                                                                                                                                                                        

if (IsUp "olist-mongodb") {
    $mg = Exec "olist-mongodb" "mongosh --quiet -u root -p mongopw --eval \`"db=db.getSiblingDB('olist');print('products:'+db.products.countDocuments()+' reviews:'+db.reviews.countDocuments())\`"" 20
    Log "MongoDB: $mg"
} else { Log "MongoDB down" "ERR"; $script:Issues.Add("MongoDB down") }

#                                                                                                                                                                                                                                        
Hdr "7. POSTGRESQL"
#                                                                                                                                                                                                                                        

if (IsUp "olist-postgres") {
    $pg = Exec "olist-postgres" "psql -U olist_user -d olist -t -c \`"SELECT 'fact_orders:'||COUNT(*) FROM fact_orders UNION ALL SELECT 'dim_date:'||COUNT(*) FROM dim_date UNION ALL SELECT 'dim_customers:'||COUNT(*) FROM dim_customers\`"" 20
    Log "PostgreSQL:`n$pg"
    if ($pg -match "fact_orders") { Log "Star schema present" "OK" }
    else { Log "Star schema may be missing" "WARN"; $script:Issues.Add("PG schema missing") }
} else { Log "PostgreSQL down" "ERR"; $script:Issues.Add("PostgreSQL down") }

#                                                                                                                                                                                                                                        
Hdr "8. MINIO"
#                                                                                                                                                                                                                                        

if (IsUp "olist-minio") {
    $mh = Exec "olist-minio" "curl -sf http://localhost:9000/minio/health/live && echo HEALTHY || echo DOWN"
    Log "MinIO: $mh"
} else { Log "MinIO down" "ERR"; $script:Issues.Add("MinIO down") }

#                                                                                                                                                                                                                                        
Hdr "9. SPARK LOGS (tail 30)"
#                                                                                                                                                                                                                                        

if (IsUp "olist-spark") {
    $sl = Run "logs --tail 30 olist-spark"
    Log "Spark logs:`n$sl"
    if ($sl -match "Exception|ERROR|ClassNotFound|NoClassDef") {
        Log "Spark has errors" "ERR"; $script:Issues.Add("Spark errors")
    } else { Log "No obvious Spark errors" "OK" }
} elseif ($statusMap["olist-spark"]) {
    $sl = Run "logs --tail 40 olist-spark"
    Log "Spark EXITED:`n$sl" "ERR"; $script:Issues.Add("Spark exited")
} else { Log "Spark not found" "WARN"; $script:Issues.Add("Spark missing") }

#                                                                                                                                                                                                                                        
Hdr "10. PRODUCER LOGS (tail 20)"
#                                                                                                                                                                                                                                        

if (IsUp "olist-producer") {
    $pl = Run "logs --tail 20 olist-producer"
    Log "Producer:`n$pl"
} elseif ($statusMap["olist-producer"]) {
    $pl = Run "logs --tail 20 olist-producer"
    Log "Producer (stopped):`n$pl" "WARN"
} else { Log "Producer not started" "WARN" }

#                                                                                                                                                                                                                                        
Hdr "11. VOLUMES"
#                                                                                                                                                                                                                                        

$vols = Run "volume ls"
Log "Volumes:`n$vols"

#                                                                                                                                                                                                                                        
Hdr "12. ENV FILES"
#                                                                                                                                                                                                                                        

foreach ($f in @(".env", "docker_versions.env", "docker-compose.yml")) {
    $p = Join-Path $ProjectRoot $f
    if (Test-Path $p) { Log "$f    " "OK" }
    else { Log "$f MISSING" "ERR"; $script:Issues.Add("$f missing") }
}

# Check .env for placeholders
$envPath = Join-Path $ProjectRoot ".env"
if (Test-Path $envPath) {
    $ec = [System.IO.File]::ReadAllText($envPath)
    if ($ec -match "your-fernet-key-here") { Log "Fernet key is placeholder (OK for core, needed for Airflow)" "WARN" }
    if ($ec -match "YOUR/SLACK/WEBHOOK")   { Log "Slack webhook is placeholder" "WARN" }
}

#                                                                                                                                                                                                                                        
Hdr "SUMMARY"
#                                                                                                                                                                                                                                        

$elapsed = "{0:F1}" -f ((Get-Date) - $script:T0).TotalSeconds

if ($script:Issues.Count -eq 0) {
    Log "ALL CHECKS PASSED     no issues detected" "OK"
} else {
    Log "$($script:Issues.Count) issue(s) found:" "WARN"
    $i = 1
    foreach ($iss in $script:Issues) { Log "  $i. $iss" "ERR"; $i++ }
    Log ""
    Log "Suggested fixes:" "INFO"
    if ($script:Issues -match "machine")         { Log "  podman machine start" "INFO" }
    if ($script:Issues -match "missing|down")     { Log "  podman compose up -d" "INFO" }
    if ($script:Issues -match "Spark")            { Log "  podman build -t olist-spark ./docker/spark/" "INFO"
                                                     Log "  podman compose up -d --build spark" "INFO" }
    if ($script:Issues -match "topic")            { Log "  podman compose run --rm kafka-init" "INFO" }
    if ($script:Issues -match "SQL Server data")  { Log "  podman compose run --rm sqlserver-init" "INFO" }
    if ($script:Issues -match "PG schema")        { Log "  podman compose up -d postgres  (DDL runs on init)" "INFO" }
}

Log ""
Log "Completed in ${elapsed}s" "HDR"
Log "Full log: $LogFile" "HDR"
