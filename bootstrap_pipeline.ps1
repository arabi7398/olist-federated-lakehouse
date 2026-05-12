#Requires -Version 5.1
$ErrorActionPreference = "Continue"

$LogDir = Join-Path $PWD "logs"
if (-not (Test-Path $LogDir)) { New-Item -ItemType Directory -Path $LogDir | Out-Null }

$LogFile = Join-Path $LogDir "bootstrap_pipeline_logs.log"
$ErrorFile = Join-Path $LogDir "bootstrap_pipeline_errors.log"

if (Test-Path $LogFile) { Remove-Item $LogFile }
if (Test-Path $ErrorFile) { Remove-Item $ErrorFile }

function Log-Output([string]$msg) {
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $line = "[$timestamp] $msg"
    Write-Host $line
    Add-Content -Path $LogFile -Value $line
}

function Log-Error([string]$msg) {
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $line = "[$timestamp] ERROR: $msg"
    Write-Host $line -ForegroundColor Red
    Add-Content -Path $ErrorFile -Value $line
}

Log-Output "Starting Olist Pipeline Core Stack..."
try {
    # Ensure containers are up
    podman compose up -d 2>> $ErrorFile >> $LogFile
    
    # 1. Wait for Critical Services Health (Kafka, Postgres, MinIO, SQLServer, MongoDB)
    $CoreContainers = @("olist-kafka", "olist-postgres", "olist-minio", "olist-sqlserver", "olist-mongodb")
    foreach ($container in $CoreContainers) {
        Log-Output "Waiting for $container to be healthy..."
        $healthy = $false
        $retry = 0
        while (-not $healthy -and $retry -lt 30) {
            $status = podman inspect $container --format "{{.State.Health.Status}}" 2>$null
            if ($status -eq "healthy") {
                $healthy = $true
                Log-Output "$container is HEALTHY."
            }
            else {
                Start-Sleep -Seconds 5
                $retry++
            }
        }
        if (-not $healthy) {
            Log-Error "$container failed to reach healthy state after 150s."
        }
    }

    # 2. Specific Kafka Connectivity Check
    Log-Output "Verifying Kafka broker connectivity..."
    $kafkaRetry = 0
    $kafkaReady = $false
    while (-not $kafkaReady -and $kafkaRetry -lt 10) {
        $check = podman exec olist-kafka kafka-broker-api-versions --bootstrap-server localhost:9092 2>$null
        if ($check -match "id: 1") {
            $kafkaReady = $true
            Log-Output "Kafka broker is RESPONDING."
        }
        else {
            Start-Sleep -Seconds 5
            $kafkaRetry++
        }
    }

    # 3. Check Init Containers Exit Status
    $InitContainers = @("olist-kafka-init", "olist-sqlserver-init", "olist-mongodb-init", "olist-minio-init")
    foreach ($container in $InitContainers) {
        $exitCode = podman inspect $container --format "{{.State.ExitCode}}"
        if ($exitCode -eq "0") {
            Log-Output "$container completed SUCCESSFULY."
        }
        else {
            Log-Error "$container failed with exit code $exitCode."
            podman logs $container 2>> $ErrorFile >> $ErrorFile
        }
    }

    # 4. Final check for Dependent Services
    $DepContainers = @("olist-schema-registry", "olist-producer", "olist-spark")
    foreach ($container in $DepContainers) {
        $state = podman inspect $container --format "{{.State.Status}}"
        if ($state -eq "running") {
            Log-Output "$container is RUNNING."
        }
        else {
            Log-Error "$container is NOT running (State: $state)."
            podman logs $container 2>> $ErrorFile >> $ErrorFile
        }
    }

}
catch {
    Log-Error "Unexpected failure in bootstrap script: $($_.Exception.Message)"
}

Log-Output "Bootstrap Script Completed. Review logs for any highlighted errors."
$InitContainers = @("olist-kafka-init", "olist-sqlserver-init", "olist-mongodb-init", "olist-minio-init")
foreach ($container in $InitContainers) {
    $exitCode = podman inspect $container --format "{{.State.ExitCode}}"
    if ($exitCode -eq "0") {
        Log-Output "$container completed SUCCESSFULY."
    }
    else {
        Log-Error "$container failed with exit code $exitCode."
        podman logs $container 2>> $ErrorFile >> $ErrorFile
    }
}

# 4. Final check for Dependent Services
$DepContainers = @("olist-schema-registry", "olist-producer", "olist-spark")
foreach ($container in $DepContainers) {
    $state = podman inspect $container --format "{{.State.Status}}"
    if ($state -eq "running") {
        Log-Output "$container is RUNNING."
    }
    else {
        Log-Error "$container is NOT running (State: $state)."
        podman logs $container 2>> $ErrorFile >> $ErrorFile
    }
}

} catch {
    Log-Error "Unexpected failure in bootstrap script: $($_.Exception.Message)"
}

Log-Output "Bootstrap Script Completed. Review logs for any highlighted errors."
