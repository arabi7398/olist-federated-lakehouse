# Staggered Local Testing Strategy

> [!NOTE]
> **Purpose**: This document outlines the two-phase staggered testing strategy designed to safely validate the entire 26+ container Olist Federated Lakehouse ecosystem locally without exceeding the strict 16GB memory limit or causing WSL2/Podman backend crashes.

By splitting the ecosystem into two distinct test phases, we can thoroughly validate both the transactional data generation layer (V1) and the analytical federation layer (V2) independently, while keeping the Grafana LGTM observability stack running throughout both phases to monitor resource consumption.

---

## Phase 1: Core V1 Pipeline & Observability
**Status:** ✅ **Verified & Completed**

This phase proved that raw data ingestion, real-time structured streaming, data durability, and our unified monitoring stack function flawlessly. To avoid memory starvation, heavy orchestration and lakehouse components were deliberately omitted.

### Included Services
- **Data Stores**: SQL Server, MongoDB, PostgreSQL, MinIO
- **Streaming**: Kafka (KRaft), Schema Registry, Python Producer
- **Processing**: PySpark Structured Streaming
- **Observability**: Prometheus, Grafana, Loki, Tempo, Alloy, Node Exporter, Pushgateway

### Excluded Services
- *Lakehouse*: ClickHouse, Iceberg REST Catalog, Trino, Flink
- *CDC*: Debezium, PeerDB
- *Orchestration*: Airflow, Kestra, dbt

### Validation Results
1. **Data Ingestion**: The Python producer successfully emitted nested JSON payloads to `olist.orders`.
2. **Spark Streaming**: PySpark ingested the Kafka stream, joined it against static SQL Server tables, applied watermarking, and executed exactly-once upserts into PostgreSQL.
3. **Data Quality**: Invalid records were successfully routed to the `olist.orders.dlq` dead-letter queue.
4. **Data Durability**: MinIO received partitioned Parquet files (`s3a://olist-raw/orders/`).
5. **Observability**: The unified 21-panel **"Database & Streaming Overview"** Grafana dashboard successfully rendered live metrics natively scraped via Grafana Alloy. No WSL/Podman crashes occurred.

---

## Phase 2: V2 Lakehouse Federation & CDC
**Status:** ⏳ **Pending Execution**

In this phase, we will gracefully shut down the heavy V1 ingestion engines (PySpark, Python Producer) and bring up the modern V2 analytical stack. This validates the Change Data Capture (CDC) pipelines and cross-database SQL federation.

### Included Services
- **Data Stores**: SQL Server, MongoDB, PostgreSQL, MinIO
- **Lakehouse**: ClickHouse, Iceberg REST Catalog, Flink
- **Federation**: Trino
- **CDC**: PeerDB
- **Orchestration**: Kestra, dbt
- **Observability**: Prometheus, Grafana, Loki, Tempo, Alloy

### Excluded Services
- *V1 Ingestion*: PySpark Structured Streaming, Python Producer

### Execution & Test Plan
> [!WARNING]
> Before beginning Phase 2, you must stop the V1 heavy lifters to free up at least ~4GB of RAM:
> `podman stop olist-spark olist-producer`

1. **CDC Validation (PeerDB)**
   - Trigger a simulated order update in PostgreSQL (or SQL Server, if testing full trace).
   - Verify that PeerDB captures the WAL/Binlog change and streams the CDC payload directly into ClickHouse (no Kafka intermediary).
2. **Lakehouse Ingestion (Flink/ClickHouse)**
   - Verify that Apache Flink consumes the CDC stream and populates the Apache Iceberg tables stored in MinIO.
   - Verify that ClickHouse Materialized Views update correctly with the new CDC events.
3. **Federation Testing (Trino)**
   - Connect to the Trino CLI.
   - Execute a cross-catalog JOIN query (e.g., Joining `postgresql.olist.fact_orders` with `iceberg.default.customer_events`).
   - Validate that the Trino query executes successfully and pushes down predicates to the underlying sources.
4. **Orchestration (Kestra & dbt)**
   - Manually trigger the `dbt_dag` in Kestra.
   - Ensure the dbt transformations compile and execute against ClickHouse exclusively (using the `dbt-clickhouse` adapter).
5. **Observability & New Dashboard Design**
   - We will design a **brand new Grafana dashboard** specifically tailored to monitor the V2 Stack.
   - This new panel will track Trino query latency, Iceberg commit rates, PeerDB CDC lag, and Flink checkpoint durations.
6. **End-to-End Pipeline Trace Verification**
   - Trigger one SQL Server row update and trace the full federation path: `SQL Server` → `PeerDB` → `ClickHouse` → `Flink` → `Iceberg` → `Trino federation query` → `dbt model refresh`.

### Rollback / Recovery Guard
If Podman experiences an Out-Of-Memory (OOM) lockup during Phase 2 testing, immediately run the recovery script:
```powershell
wsl --shutdown
podman machine start
.\scripts\start_sequentially.ps1
```
