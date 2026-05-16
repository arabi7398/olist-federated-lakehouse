$response = Invoke-WebRequest -Uri "http://localhost:9090/api/v1/label/__name__/values" -UseBasicParsing
$json = $response.Content | ConvertFrom-Json
$metrics = $json.data

Write-Host "--- MongoDB Metrics ---"
$metrics | Where-Object { $_ -match "mongo" } | Select-Object -First 5

Write-Host "`n--- SQL Server Metrics ---"
$metrics | Where-Object { $_ -match "mssql|sqlserver" } | Select-Object -First 5

Write-Host "`n--- MinIO Metrics ---"
$metrics | Where-Object { $_ -match "minio" } | Select-Object -First 5
