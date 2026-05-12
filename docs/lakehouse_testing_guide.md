# Federated Lakehouse Testing & KPI Extraction Guide

This document serves as the authoritative cheat sheet for verifying your local V2 Federated Lakehouse (Phase 6) and executing analytical queries across your disparate data sources using Trino.

## 0. Local Lakehouse Architecture

Before diving into the testing commands, here is the high-level architecture of your local Federated Lakehouse:

```mermaid
graph TD
    subgraph Operational Sources
        SQL[SQL Server<br>Customers/Sellers]
        MONGO[MongoDB<br>Reviews/Products]
    end

    subgraph CDC & Streaming
        DEB[Debezium Connect]
        KAFKA[Kafka Event Bus]
        SQL --> DEB
        MONGO --> DEB
        DEB -->|JSON Events| KAFKA
    end

    subgraph Analytics & Storage
        CLICK[ClickHouse<br>Real-Time KPIs]
        ICE[Apache Iceberg<br>Historical Fact Tables]
        KAFKA -->|Materialized Views| CLICK
        KAFKA -->|Streaming Sink| ICE
    end

    subgraph Federation Engine
        TRINO[Trino Gateway Hub]
        TRINO -.->|Catalog| SQL
        TRINO -.->|Catalog| MONGO
        TRINO -.->|Catalog| CLICK
        TRINO -.->|Catalog| ICE
        TRINO -.->|Catalog| PG[PostgreSQL<br>Warehouse]
    end
```

### Component Glossary: Why is each tool here?
*   **SQL Server (Operational)**: Simulates a traditional RDBMS holding structured master data (Customers, Sellers).
*   **MongoDB (Operational)**: Simulates a modern NoSQL database holding unstructured or document-heavy data (Product Catalogs, User Reviews).
*   **Debezium (CDC)**: Listens to the internal transaction logs of SQL Server and MongoDB. When a record changes, it instantly generates a real-time event.
*   **Kafka (Event Bus)**: The central nervous system. It buffers high-throughput events from Debezium and the Producer so analytics engines aren't overwhelmed.
*   **ClickHouse (Real-Time OLAP)**: Built for extreme speed. It ingests Kafka streams and updates Materialized Views in milliseconds for live KPI dashboards.
*   **Apache Iceberg (Lakehouse Storage)**: A table format (sitting on MinIO/S3) that provides massive, cheap historical storage with ACID guarantees.
*   **Trino (Federation Engine)**: The "God" query engine. It allows you to write a single SQL query that seamlessly joins real-time ClickHouse data with historical Iceberg data without having to copy data between them.

### How Real-Time Traffic is Generated
To simulate a live e-commerce platform using the static Kaggle Olist dataset, the pipeline employs a traffic generator:
1. **Download & Seed**: The raw CSVs are placed in the `./data` folder. On startup, init scripts automatically bulk-insert the static master data into SQL Server and MongoDB.
2. **The Producer Container**: The `olist-producer` Python service reads the remaining transaction CSVs (Orders, Order Items).
3. **Timestamp Shifting**: To make the data look "alive," the producer shifts the historical 2017/2018 timestamps to the current date/time.
4. **Live Streaming**: It loops through the dataset, emitting nested JSON events into the `olist.orders` Kafka topic at a rate of 10 messages per second, perfectly mimicking a live stream of customer checkouts.

## 1. System Health Verification

Before running any analytical queries, ensure the foundational infrastructure is healthy.

### Verify Container Status
The Lakehouse relies on 6 core containers. Run the verification script to check their health and Trino catalog bindings:
```powershell
# Run the automated verification script
powershell -ExecutionPolicy Bypass -File .\verify_all_services.ps1
```

> [!IMPORTANT]
> If any containers report as `exited` or `Error`, or if the verification script hangs for more than a few minutes, you may have experienced a WSL backend crash due to memory load. Recover using `wsl --shutdown` and `podman machine start`.

## 2. Accessing the Trino Federation Hub

Trino is the query engine that bridges your operational databases (SQL Server, MongoDB) with your analytical stores (ClickHouse, Iceberg). 

You can connect to the Trino CLI directly through the container:
```powershell
podman exec -it olist-trino trino
```

Once inside the `trino>` prompt, you can verify your active connections:
```sql
-- Ensure all 5 catalogs (clickhouse, iceberg, mongodb, postgresql, sqlserver) are present
SHOW CATALOGS;
```

## 3. Extracting KPI Reports (ClickHouse)

ClickHouse handles your real-time, sub-second analytics. As Debezium streams CDC events from SQL Server/MongoDB into Kafka, ClickHouse Materialized Views aggregate this data instantly.

### Real-time Revenue & Order Volume
To fetch the latest operational KPIs from ClickHouse via Trino:

```sql
-- Fetch daily aggregated sales KPIs
SELECT 
    order_date,
    total_orders,
    total_revenue,
    average_order_value
FROM clickhouse.default.sales_kpi_mv
ORDER BY order_date DESC
LIMIT 10;
```

> [!TIP]
> **Why use Trino to query ClickHouse?** 
> While you *can* query ClickHouse directly on port 8123, querying it through Trino allows you to seamlessly join these real-time KPIs with slow-moving historical data in Iceberg without moving any data.

## 4. Deep Dive Historical Analysis (Iceberg)

Apache Iceberg acts as your massive, scalable storage layer (sitting on top of MinIO/S3). This is where massive historical fact tables are kept.

### Product Performance Deep Dive
```sql
-- Querying massive historical data stored in Parquet/Iceberg formats
SELECT 
    p.product_category_name,
    COUNT(i.order_id) as total_items_sold,
    SUM(i.price) as total_category_revenue
FROM iceberg.default.fact_order_items i
JOIN iceberg.default.dim_products p ON i.product_id = p.product_id
GROUP BY p.product_category_name
ORDER BY total_category_revenue DESC
LIMIT 5;
```

## 5. The "God Query": Federated Joins

The true power of the Federated Lakehouse is joining data across different databases in a single query.

**Scenario**: You want to see if recent customer reviews (flowing into **MongoDB**) correlate with historical shipping delays (stored in **Iceberg**) for a specific customer demographic (stored in **SQL Server**).

```sql
-- Join MongoDB, Iceberg, and SQL Server in one query!
SELECT 
    s.customer_state,
    AVG(m.review_score) as avg_recent_satisfaction,
    AVG(i.shipping_delay_days) as avg_historical_delay
FROM mongodb.olist.reviews m
JOIN iceberg.default.fact_orders i ON m.order_id = i.order_id
JOIN sqlserver.dbo.customers s ON i.customer_id = s.customer_id
WHERE m.review_creation_date >= current_date - interval '30' day
GROUP BY s.customer_state
ORDER BY avg_recent_satisfaction ASC;
```

> [!CAUTION]
> **Resource Limits**: Federated queries push processing down to the underlying databases when possible (Predicate Pushdown), but large cross-database joins pull data into Trino's memory. With your **15GB system limit**, avoid running federated joins on unindexed columns or without `WHERE` clauses filtering down the date ranges.
