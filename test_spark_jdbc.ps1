#Requires -Version 5.1
$ErrorActionPreference = "Continue"

$LogDir = Join-Path $PWD "logs"
if (-not (Test-Path $LogDir)) { New-Item -ItemType Directory -Path $LogDir | Out-Null }

$LogFile = Join-Path $LogDir "spark_test_logs.log"
$ErrorFile = Join-Path $LogDir "spark_test_errors.log"

# Clear previous logs
if (Test-Path $LogFile) { Remove-Item $LogFile }
if (Test-Path $ErrorFile) { Remove-Item $ErrorFile }

Write-Host "Restarting olist-spark container..."
# Redirect both stdout and stderr of the restart command
podman compose restart spark >> $LogFile 2>> $ErrorFile

Write-Host "Waiting 25 seconds for Spark stream processor to boot and process..."
Start-Sleep -Seconds 25

Write-Host "Capturing application logs..."
# Podman logs: stdout > LogFile, stderr >> ErrorFile
podman logs olist-spark >> $LogFile 2>> $ErrorFile

Write-Host "Test complete! Check the files."
if (Test-Path $ErrorFile) {
    if ((Get-Item $ErrorFile).length -gt 0) {
        Write-Host "WARNING: Errors detected. File size > 0 in logs/spark_test_errors.log" -ForegroundColor Yellow
    } else {
        Write-Host "SUCCESS: Error log is empty!" -ForegroundColor Green
    }
}
Write-Host "Done."
