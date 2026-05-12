# Olist Data Pipeline V2: Federated Lakehouse Walkthrough

This guide provides a step-by-step walkthrough of the Phase 6 (V2) enhancements, focusing on data federation, lakehouse table formats, and real-time analytics.

## Step 1: Start the Lakehouse Stack
To enable the V2 components, you must use the `lakehouse` profile. This profile includes Trino, ClickHouse, Iceberg, and the CDC infrastructure.

```powershell
# Set Docker Host for Podman
$env:DOCKER_HOST="npipe:////./pipe/podman-machine-default"

# Bring up the lakehouse profile
docker compose --profile lakehouse up -d
```

## Step 2: Verify Data Federation (Trino)
Trino acts as the entry point for all federated queries. It connects to your existing PostgreSQL warehouse, the new ClickHouse analytics engine, and the Iceberg storage layer.

1.  **Check Catalogs:**
    ```powershell
    podman exec olist-trino trino --execute "SHOW CATALOGS;"
    ```
    You should see `postgresql`, `clickhouse`, and `iceberg`.

2.  **Cross-Catalog Query:**
    You can now join data between PostgreSQL and ClickHouse in a single SQL statement!
    ```powershell
    podman exec olist-trino trino --execute "SELECT count(*) FROM postgresql.public.fact_orders;"
    ```

## Step 3: Setting up CDC (Debezium/PeerDB)
Phase 6 introduces Change Data Capture (CDC) to capture every single database change from SQL Server and MongoDB in real-time.

1.  **PeerDB Dashboard:**
    Open `http://localhost:3000` (PeerDB port) to manage PostgreSQL CDC.

2.  **Debezium Connectors:**
    Debezium is used for the sources (SQL Server/MongoDB). You can check the connector status:
    ```powershell
    Invoke-RestMethod -Uri "http://localhost:8083/connectors"
    ```

## Step 4: Real-time Analytics (ClickHouse)
ClickHouse is optimized for blazing-fast aggregations. 

1.  **Access ClickHouse CLI:**
    ```powershell
    podman exec -it olist-clickhouse clickhouse-client
    ```

2.  **Verify Data Sync:**
    Trino can be used to push data from PostgreSQL to ClickHouse for high-performance reporting.

## Step 5: Modern Orchestration (Kestra)
Kestra is the V2 alternative to Airflow, providing a more event-driven approach to orchestration.

1.  **Kestra UI:**
    Open `http://localhost:8085` to view the Kestra dashboard.

---
**Troubleshooting:**
- If Trino fails to start, ensure the `lakehouse/trino/catalog/` directory on your host contains the `.properties` files.
- Monitor logs using `podman logs -f olist-trino`.
