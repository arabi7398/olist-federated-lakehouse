#!/bin/bash

# Wait for Debezium to be ready
echo "Waiting for Debezium to be ready..."
until curl -s http://localhost:8083/connectors > /dev/null; do
  sleep 5
done

echo "Registering SQL Server Connector..."
curl -i -X POST -H "Accept:application/json" -H "Content-Type:application/json" http://localhost:8083/connectors/ -d '{
  "name": "sqlserver-connector",
  "config": {
    "connector.class": "io.debezium.connector.sqlserver.SqlServerConnector",
    "database.hostname": "sqlserver",
    "database.port": "1433",
    "database.user": "sa",
    "database.password": "YourStrong!Passw0rd",
    "database.names": "olist",
    "topic.prefix": "sqlserver",
    "table.include.list": "dbo.customers,dbo.sellers",
    "schema.history.internal.kafka.bootstrap.servers": "kafka:29092",
    "schema.history.internal.kafka.topic": "schema-history.sqlserver"
  }
}'

echo -e "\nRegistering MongoDB Connector..."
curl -i -X POST -H "Accept:application/json" -H "Content-Type:application/json" http://localhost:8083/connectors/ -d '{
  "name": "mongodb-connector",
  "config": {
    "connector.class": "io.debezium.connector.mongodb.MongoDbConnector",
    "mongodb.hosts": "mongodb:27017",
    "mongodb.user": "root",
    "mongodb.password": "mongopw",
    "mongodb.name": "olist",
    "collection.include.list": "olist.products,olist.reviews",
    "topic.prefix": "mongodb"
  }
}'

echo -e "\nConnectors registered:"
curl -s http://localhost:8083/connectors
