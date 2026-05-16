$ErrorActionPreference = "Continue"

$response = Invoke-WebRequest -Uri "http://localhost:9090/api/v1/label/__name__/values" -UseBasicParsing
$json = $response.Content | ConvertFrom-Json
$metrics = $json.data

$sizeMetric = $metrics | Where-Object { $_ -match "mongodb_dbstats_dataSize|mongodb_ss_dataSize" } | Select-Object -First 1

if (-not $sizeMetric) {
    # Fallback to WT cache size if standard data size isn't found
    $sizeMetric = $metrics | Where-Object { $_ -match "mongodb_ss_wt_cache_bytes_currently_in_the_cache" } | Select-Object -First 1
}

if ($sizeMetric) {
    Write-Host "Found metric: $sizeMetric" -ForegroundColor Green
    
    # Update python script
    $pyFile = "c:\Users\Omar Aly\Downloads\DPro\scripts\generate_unified_dashboard.py"
    $pyContent = Get-Content $pyFile
    $pyContent = $pyContent -replace "mongodb_mongod_storage_data_size", $sizeMetric
    Set-Content -Path $pyFile -Value $pyContent
    
    # Update verify script
    $vFile = "c:\Users\Omar Aly\Downloads\DPro\scripts\verify_db_metrics.ps1"
    $vContent = Get-Content $vFile
    $vContent = $vContent -replace "mongodb_mongod_storage_data_size", $sizeMetric
    Set-Content -Path $vFile -Value $vContent
    
    Write-Host "Updated scripts to use $sizeMetric" -ForegroundColor Green
} else {
    Write-Host "Could not find a valid MongoDB size metric." -ForegroundColor Red
}
