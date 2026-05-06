# V2 Architectural Roadmap: Project Phases Enhancements

This document explores an advanced evolution of the Olist Data Pipeline. It maps how our foundational pipeline (Kafka/PySpark/PostgreSQL) can be upgraded into a **Real-Time Federated Lakehouse Architecture** leveraging enterprise-grade components. 

Below is an outline of how each phase is enhanced utilizing modern streaming, open table formats, and specialized orchestration, including the strategic business and technical justification (**"Why we chose this"**) for each technology.

---

## 1. Phase 1 Enhancements: Source Ingestion via CDC
**Current Setup:** Python scripts manually polling CSVs and acting as mock producers.
**V2 Architecture:** **Debezium & PeerDB (Change Data Capture)**

We replace mock polling with true log-based Change Data Capture (CDC):
- **PeerDB:** Deployed for our PostgreSQL environments. 
  - **Why?** PeerDB is purpose-built specifically for Postgres-native, ultra-fast streaming replication. By natively utilizing Postgres logical decoding, it is fundamentally lighter and faster than generalized CDC tools, preventing replication lag during heavy OLTP transaction spikes.
- **Debezium:** Attaches to the transaction logs (WAL/Oplog) for SQL Server and MongoDB.
  - **Why?** It is the industry gold-standard for heterogeneous CDC. guarantees zero data loss, completely eliminates source-database polling queries (saving CPU on the production database), and organically retains historical state changes (SCD Type 2) as streaming events.

## 2. Phase 2 Enhancements: True Streaming with Flink / Talend
**Current Setup:** PySpark Structured Streaming (micro-batching).
**V2 Architecture:** **Apache Flink** OR **Talend**

- **Apache Flink:** Replaces PySpark for the Analytics Stream Processor. 
  - **Why?** Unlike PySpark's micro-batch approach (which introduces latency waiting for batch windows), Flink is a *true* event-driven stream processor. It offers true millisecond latency and superior state management, allowing us to perform massive real-time window aggregations (e.g., rolling 5-minute GMV alerts) safely without memory exhaustion.
- **Talend (Data Fabric/ESB):** Integrates natively alongside Flink.
  - **Why?** Enterprise environments require vast, complex Enterprise Service Bus (ESB) routing and API exposure. Talend provides robust drag-and-drop ESB routes to shunt specific operational data away from analytical queues and directly into operational CRM endpoints or microservices.

## 3. Phase 3 Enhancements: Apache Iceberg, Redshift, and ClickHouse
**Current Setup:** MinIO (Raw partitioned Parquet) + Local PostgreSQL (dbt transformations).
**V2 Architecture:** **Apache Iceberg Lakehouse + Redshift & ClickHouse**

We break our storage into a true lakehouse layout:
1. **Apache Iceberg (The Open Table Format):** Flink writes raw stream outputs onto MinIO/S3 not just as loose Parquet files, but organized strictly as Iceberg tables. 
   - **Why?** Raw Parquet files suffer from the "small file problem" and lack transactionality. Apache Iceberg grants ACID transactional guarantees, schema evolution (handling upstream column changes automatically), and time-travel querying (querying the data exactly as it looked yesterday) directly on the Data Lake without needing a database engine.
2. **Amazon Redshift (Strategic Data Warehouse):** dbt runs batch transformations consuming directly from the robust Iceberg layer in S3.
   - **Why?** Redshift is optimized for massive parallel processing (MPP) of complex, multi-TB historical joins. It is the perfect home for delivering trusted "Gold" monthly reporting marts to executives.
3. **ClickHouse (The Real-Time OLAP):** ClickHouse attaches seamlessly via its Kafka engine directly to the `olist.orders` topic. 
   - **Why?** Redshift is incredibly slow for real-time insert-heavy operations. ClickHouse provides sub-second query latency over streaming metrics to power live, customer-facing dashboards that traditional Data Warehouses physically cannot calculate fast enough interactively.

## 4. The New Federation Layer: Trino
**Current Setup:** N/A (Analysts query PostgreSQL directly).
**V2 Architecture:** **Trino (Distributed SQL Engine)**

With data spread across Apache Iceberg (MinIO), ClickHouse, and Redshift, analysts face a "data silo" problem. We deploy **Trino** on top of the entire stack.
- **Why?** Trino stops the need for constant ETL data movement. Trino natively understands Iceberg metadata tables and different database dialects. Analysts write a *single SQL query* federating real-time logs physically located in ClickHouse with historical Iceberg data and Redshift aggregates, completely isolating the user from the backend complexity.

## 5. Orchestration Rethink: Kestra vs Airflow
**Current Setup:** Apache Airflow (stubbed in configuration).
**V2 Architecture:** **Kestra (Event-Driven Declarative Orchestration)**

Airflow strictly relies on time-based schedules (Cron) and procedural Python logic. 
- **Kestra** is written in declarative YAML and is fundamentally **event-driven**.
- **Why?** Because our V2 pipeline is heavily streaming, time-based batching becomes a bottleneck. When Flink finishes checkpointing a new Apache Iceberg snapshot to S3, Kestra can instantly detect the webhook/file-creation event and immediately trigger a Trino query or a dbt Redshift job. It closes the execution gap with zero scheduled polling required.

---

### V2 Architecture Component Map

```mermaid
graph TD
    s1[SQL Server / MongoDB] -->|CDC / Debezium| K[Kafka]
    s2[PostgreSQL] -->|CDC / PeerDB| K
    
    K -->|True Streaming| F[Apache Flink]
    K -->|Real-Time OLAP| CH[(ClickHouse)]
    
    F -->|ACID Transactions| ICE[Apache Iceberg Tables<br/>MinIO / S3]
    
    ICE -->|Batch Load| RS[(Redshift)]
    dbt[dbt] -->|Transforms| RS 
    
    T[Trino SQL Federation] -.->|Native Reads| ICE
    T -.->|Queries| CH
    T -.->|Queries| RS
    
    Kestra[Kestra Orchestration] -.->|Event Triggers| F
    Kestra -.->|Event Triggers| dbt
```
