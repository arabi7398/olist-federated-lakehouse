$response = Invoke-WebRequest -Uri "http://localhost:9090/api/v1/label/__name__/values" -UseBasicParsing
$json = $response.Content | ConvertFrom-Json
$metrics = $json.data

Write-Host "--- MongoDB Size Metrics ---"
$metrics | Where-Object { $_ -match "mongo.*size" } 
