Write-Host "Waiting for Debezium to be ready..."
while ($true) {
    try {
        $response = Invoke-RestMethod -Uri "http://localhost:8083/connectors" -Method Get
        break
    } catch {
        Start-Sleep -Seconds 5
    }
}

Write-Host "Registering SQL Server Connector..."
$sqlserverConfig = @{
    name = "sqlserver-connector"
    config = @{
        "connector.class" = "io.debezium.connector.sqlserver.SqlServerConnector"
        "database.hostname" = "sqlserver"
        "database.port" = "1433"
        "database.user" = "sa"
        "database.password" = "YourStrong!Passw0rd"
        "database.names" = "olist"
        "topic.prefix" = "sqlserver"
        "table.include.list" = "dbo.customers,dbo.sellers"
        "schema.history.internal.kafka.bootstrap.servers" = "kafka:29092"
        "schema.history.internal.kafka.topic" = "schema-history.sqlserver"
    }
}
$sqlserverConfigJson = $sqlserverConfig | ConvertTo-Json -Depth 10
Invoke-RestMethod -Uri "http://localhost:8083/connectors/" -Method Post -Body $sqlserverConfigJson -ContentType "application/json"

Write-Host "`nRegistering MongoDB Connector..."
$mongodbConfig = @{
    name = "mongodb-connector"
    config = @{
        "connector.class" = "io.debezium.connector.mongodb.MongoDbConnector"
        "mongodb.hosts" = "mongodb:27017"
        "mongodb.user" = "root"
        "mongodb.password" = "mongopw"
        "mongodb.name" = "olist"
        "collection.include.list" = "olist.products,olist.reviews"
        "topic.prefix" = "mongodb"
    }
}
$mongodbConfigJson = $mongodbConfig | ConvertTo-Json -Depth 10
Invoke-RestMethod -Uri "http://localhost:8083/connectors/" -Method Post -Body $mongodbConfigJson -ContentType "application/json"

Write-Host "`nConnectors registered:"
Invoke-RestMethod -Uri "http://localhost:8083/connectors" -Method Get
