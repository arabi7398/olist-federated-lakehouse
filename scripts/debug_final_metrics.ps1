$ErrorActionPreference = "Continue"

$response = Invoke-WebRequest -Uri "http://localhost:9090/api/v1/label/__name__/values" -UseBasicParsing
$json = $response.Content | ConvertFrom-Json
$metrics = $json.data

Write-Host "--- Kafka Metrics ---"
$metrics | Where-Object { $_ -match "kafka" } | Select-Object -First 15

Write-Host "`n--- MinIO Network Metrics ---"
$metrics | Where-Object { $_ -match "minio.*network|minio.*bytes" }
