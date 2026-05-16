<#
.SYNOPSIS
    Alloy Log Scrape Verification
.DESCRIPTION
    Queries Loki to verify which containers Grafana Alloy is successfully
    collecting logs from and displays the log volume per container over the last hour.
.NOTES
    ASCII-only.
#>

$ErrorActionPreference = "Continue"

Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "  ALLOY LOG SCRAPE VERIFICATION" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""

# 1. Fetch the list of container labels Loki knows about
Write-Host "[1/2] Fetching Discovered Containers..." -ForegroundColor Gray
try {
    $labelResponse = Invoke-WebRequest -Uri "http://localhost:3100/loki/api/v1/label/container/values" -UseBasicParsing -ErrorAction Stop
    $labelJson = $labelResponse.Content | ConvertFrom-Json
    
    if ($labelJson.status -eq "success") {
        $containers = $labelJson.data
        $count = $containers.Count
        Write-Host "  -> Found logs for $($count) containers:" -ForegroundColor Green
        foreach ($c in $containers) {
            Write-Host "     - $($c)" -ForegroundColor White
        }
    } else {
        Write-Host "  [FAIL] Failed to retrieve container labels." -ForegroundColor Red
    }
} catch {
    Write-Host "  [FAIL] Error connecting to Loki: $($_.Exception.Message)" -ForegroundColor Red
}

Write-Host ""

# 2. Fetch log volume per container over the last hour
Write-Host "[2/2] Fetching Log Volume (Last 1 Hour)..." -ForegroundColor Gray
try {
    $query = [uri]::EscapeDataString('count_over_time({container=~".+"}[1h])')
    $volumeResponse = Invoke-WebRequest -Uri "http://localhost:3100/loki/api/v1/query?query=$($query)" -UseBasicParsing -ErrorAction Stop
    $volumeJson = $volumeResponse.Content | ConvertFrom-Json

    if ($volumeJson.status -eq "success" -and $volumeJson.data.result) {
        $results = $volumeJson.data.result
        
        Write-Host "  Container                      Log Lines" -ForegroundColor White
        Write-Host "  ---------                      ---------" -ForegroundColor DarkGray
        
        foreach ($r in $results) {
            $containerName = $r.metric.container
            if (-not $containerName) {
                $containerName = "Unknown"
            }
            # The value is an array like [timestamp, "value"]
            $logCount = $r.value[1]
            
            $paddedName = $containerName.PadRight(30)
            Write-Host "  $($paddedName) $($logCount)" -ForegroundColor Gray
        }
    } else {
        Write-Host "  [WARN] No volume data returned or parsing failed." -ForegroundColor Yellow
    }
} catch {
    Write-Host "  [FAIL] Error querying Loki for volume: $($_.Exception.Message)" -ForegroundColor Red
}

Write-Host ""
Write-Host "============================================================" -ForegroundColor Cyan
