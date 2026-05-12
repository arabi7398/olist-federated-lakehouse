<#
.SYNOPSIS
    Register Debezium CDC Connectors
.DESCRIPTION
    Sends JSON configurations to the Debezium Connect API.
#>

$ErrorActionPreference = "Stop"

$DEBEZIUM_URL = "http://localhost:8083/connectors"

Write-Host "[INFO] Registering SQL Server Connector..." -ForegroundColor Gray
$sql_config = Get-Content -Path "lakehouse/debezium/sqlserver-connector.json" -Raw
try {
    Invoke-RestMethod -Uri $DEBEZIUM_URL -Method Post -Body $sql_config -ContentType "application/json"
    Write-Host "[OK] SQL Server Connector Registered." -ForegroundColor Green
} catch {
    if ($_.Exception.Response.StatusCode -eq "Conflict") {
        Write-Host "[INFO] SQL Server Connector already exists." -ForegroundColor Yellow
    } else {
        throw $_
    }
}

Write-Host "[INFO] Registering MongoDB Connector..." -ForegroundColor Gray
$mongo_config = Get-Content -Path "lakehouse/debezium/mongodb-connector.json" -Raw
try {
    Invoke-RestMethod -Uri $DEBEZIUM_URL -Method Post -Body $mongo_config -ContentType "application/json"
    Write-Host "[OK] MongoDB Connector Registered." -ForegroundColor Green
} catch {
    if ($_.Exception.Response.StatusCode -eq "Conflict") {
        Write-Host "[INFO] MongoDB Connector already exists." -ForegroundColor Yellow
    } else {
        throw $_
    }
}

Write-Host "[INFO] Verifying Connectors Status..." -ForegroundColor Gray
Invoke-RestMethod -Uri $DEBEZIUM_URL
