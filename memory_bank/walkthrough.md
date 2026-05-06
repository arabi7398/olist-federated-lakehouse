# Walkthrough -- Olist Data Pipeline Implementation

> **Last Updated:** 2026-05-06  
> **Status:** Phases 1-3 (Data Setup + Streaming + dbt) -- **Fully Implemented & Verified**

---

## Architecture Overview

```mermaid
graph TB
    subgraph "Data Sources"
        CSV["CSV Files<br/>(6 Olist datasets)"]
        SS["SQL Server 2022<br/>(customers, sellers)"]
        MG["MongoDB 6<br/>(reviews, products)"]
    end

    subgraph "Ingestion Layer"
        P["Producer<br/>(Python + kafka-python)"]
        K["Kafka (KRaft)<br/>confluent 7.5.0"]
        SR["Schema Registry<br/>confluent 7.5.0"]
        DLQ["DLQ Topic<br/>olist.orders.dlq"]
    end

    subgraph "Processing Layer"
        SP["PySpark 3.4.1<br/>Structured Streaming"]
        QC["Quality Checks<br/>Spark Filters + GE"]
    end

    subgraph "Storage Layer"
        MI["MinIO (S3 mock)<br/>Raw Parquet"]
        PG["PostgreSQL 15<br/>Star Schema"]
    end

    CSV --> P
    P -->|Nested JSON| K
    K --> SP
    SP --> QC
    QC -->|valid| MI
    QC -->|valid| PG
    QC -->|invalid| DLQ
    SS -.->|stream-static join| SP
```

---

## 1. Docker Infrastructure

### Service Inventory (13 containers)

| Container | Image | Ports | Health |
|-----------|-------|-------|--------|
| `olist-kafka` | `confluentinc/cp-kafka:7.5.0` | 9092, 29092 | ✅ Healthy |
| `olist-schema-registry` | `confluentinc/cp-schema-registry:7.5.0` | 8081 | ✅ Healthy |
| `olist-sqlserver` | `mcr.microsoft.com/mssql/server:2022-latest` | 1433 | ✅ Healthy |
| `olist-mongodb` | `mongo:6` | 27017 | ✅ Healthy |
| `olist-mongo-express` | `mongo-express:latest` | 8082 | ✅ Running |
| `olist-minio` | `minio/minio:latest` | 9000, 9001 | ✅ Healthy |
| `olist-postgres` | `postgres:15` | 5432 | ✅ Healthy |
| `olist-spark` | `olist-spark` (custom) | 4040, 7077 | ✅ Running |
| `olist-producer` | `olist-producer` (custom) | — | ✅ Completed |
| `olist-kafka-init` | `confluentinc/cp-kafka:7.5.0` | — | ✅ Exited(0) |
| `olist-sqlserver-init` | `mcr.microsoft.com/mssql/server:2022-latest` | — | ✅ Exited(0) |
| `olist-mongodb-init` | `python:3.11-slim` | — | ✅ Exited(0) |
| `olist-minio-init` | `minio/mc:latest` | — | ✅ Exited(0) |

### Docker Compose Configuration
- [docker-compose.yml](file:///c:/Users/Omar%20Aly/Downloads/DPro/docker-compose.yml) — 388 lines
- **3 optional profiles:** `monitoring` (Prometheus/Grafana/Alertmanager), `orchestration` (Airflow), `lineage` (Marquez)
- **7 named volumes:** kafka-data, sqlserver-data, mongodb-data, minio-data, postgres-data, spark-checkpoints, prometheus-data, grafana-data, airflow-logs

### Custom Spark Dockerfile
[docker/spark/Dockerfile](file:///c:/Users/Omar%20Aly/Downloads/DPro/docker/spark/Dockerfile) — Built on `apache/spark:3.4.1`:

```dockerfile
FROM apache/spark:3.4.1
# Pre-baked connector JARs:
#   - spark-sql-kafka (Kafka structured streaming)
#   - kafka-clients (Kafka protocol)
#   - postgresql-jdbc (PostgreSQL JDBC driver)
#   - mssql-jdbc (SQL Server JDBC driver)
#   - hadoop-aws + aws-java-sdk-bundle (MinIO/S3 access)
#   - spark-redshift + redshift-jdbc (future Redshift)
#   - commons-pool2 (connection pooling)
#   - spark-token-provider-kafka (Kafka auth)
```

---

## 2. Kafka Configuration

### Topics
| Topic | Partitions | Replication | Purpose |
|-------|-----------|-------------|---------|
| `olist.orders` | 3 | 1 | Main order stream |
| `olist.orders.dlq` | 1 | 1 | Dead-letter queue for invalid records |

### KRaft Mode (No Zookeeper)
```yaml
KAFKA_PROCESS_ROLES: broker,controller
KAFKA_CONTROLLER_QUORUM_VOTERS: 1@kafka:29093
CLUSTER_ID: MkU3OEVBNTcwNTJENDM2Qk
```

---

## 3. Producer

[producer/producer.py](file:///c:/Users/Omar%20Aly/Downloads/DPro/producer/producer.py) — 233 lines

### Features
- **Nested JSON messages** — Orders with embedded items array
- **Rate limiting** — Configurable via `--rate` flag (default: 10 msg/s)
- **Loop mode** — `--loop` flag for infinite replay with timestamp shifting
- **Bad record injection** — `--inject-bad-records N` for DLQ testing
- **Retry logic** — Exponential backoff on Kafka connection (5 attempts)

### Message Schema
```json
{
  "order_id": "abc123",
  "customer_id": "cust456",
  "order_status": "delivered",
  "order_purchase_timestamp": "2018-06-15 10:30:00",
  "items": [
    {
      "order_item_id": 1,
      "product_id": "prod789",
      "seller_id": "sell012",
      "price": 59.90,
      "freight_value": 8.72
    }
  ]
}
```

---

## 4. PySpark Stream Processor

[streaming/stream_processor.py](file:///c:/Users/Omar%20Aly/Downloads/DPro/streaming/stream_processor.py) — 394 lines

### Pipeline Stages

```mermaid
flowchart LR
    A[Kafka Source] --> B[JSON Parse]
    B --> C[Timestamp Cast]
    C --> D[Explode Items]
    D --> E[Watermark<br/>10 min]
    E --> F{Stream-Static<br/>Join}
    F --> G[Validate]
    G -->|valid| H[MinIO Parquet]
    G -->|valid| I[PostgreSQL Upsert]
    G -->|invalid| J[DLQ Topic]
```

#### Stage 1: Kafka Consumption
- Reads from `olist.orders` topic with `startingOffsets: latest`
- `failOnDataLoss: false` for resilience

#### Stage 2: JSON Parsing
- Uses explicit `StructType` schema (`ORDER_SCHEMA` + nested `ITEM_SCHEMA`)
- Parses `value` column from Kafka as JSON

#### Stage 3: Timestamp Casting
- Converts 5 timestamp fields from string → `TimestampType`
- Format: `yyyy-MM-dd HH:mm:ss`

#### Stage 4: Items Explosion
- `explode_outer` on `items` array → one row per order-item
- Handles null items with `coalesce` defaults

#### Stage 5: Watermarking
- 10-minute watermark on `order_purchase_timestamp`
- Handles late-arriving data

#### Stage 6: Stream-Static Join
- Loads customers from SQL Server via JDBC
- Left join on `customer_id` → enriches with `customer_city`, `customer_state`
- Broadcast join for performance
- Graceful degradation if SQL Server unavailable

#### Stage 7: Validation (Two-Tier)

**Tier 1 — Spark Filters (every batch):**
- `order_id` not null/empty
- `customer_id` not null/empty
- `order_purchase_timestamp` not null
- `_injected_bad_record` is null

**Tier 2 — Great Expectations (every 10th batch):**
- `order_id` not null
- `customer_id` not null
- `order_status` in allowed set
- `price` between 0–100,000
- `freight_value` between 0–10,000

#### Stage 8: Multi-Sink Write (`foreachBatch`)

**MinIO (Raw Parquet):**
```python
batch_df.write.mode("append").partitionBy("order_status").parquet("s3a://olist-raw/orders/")
```

**PostgreSQL (Idempotent Upsert):**
1. Write batch to staging table via JDBC
2. Execute `INSERT ... ON CONFLICT (order_id, order_item_id) DO UPDATE SET ...`
3. Drop staging table

**DLQ (Invalid Records):**
```python
invalid_df.select(to_json(struct("*"))).write.format("kafka").option("topic", "olist.orders.dlq").save()
```

---

## 5. Supporting Modules

### [streaming/utils.py](file:///c:/Users/Omar%20Aly/Downloads/DPro/streaming/utils.py) — 80 lines
- `get_spark_session()` — SparkSession factory with Kryo serializer
- `get_jdbc_url()` — PostgreSQL JDBC URL builder
- `execute_jdbc_statement()` — psycopg2 executor with exponential backoff retry (3 attempts)
- `get_minio_config()` — MinIO connection configuration

### [streaming/quality_checks.py](file:///c:/Users/Omar%20Aly/Downloads/DPro/streaming/quality_checks.py) — 97 lines
- Great Expectations integration (optional — graceful if not installed)
- `run_ge_checks()` — Samples DataFrame, runs 5 expectations, reports pass/fail
- Non-blocking: GE failures don't halt the pipeline

---

## 6. Star Schema (PostgreSQL)

[warehouse/ddl/create_star_schema.sql](file:///c:/Users/Omar%20Aly/Downloads/DPro/warehouse/ddl/create_star_schema.sql) — 108 lines

```mermaid
erDiagram
    fact_orders ||--o{ dim_date : "date_key"
    fact_orders ||--o{ dim_customers : "customer_key"
    fact_orders ||--o{ dim_products : "product_key"
    fact_orders ||--o{ dim_sellers : "seller_key"

    fact_orders {
        varchar order_id PK
        int order_item_id PK
        int customer_key FK
        int product_key FK
        int seller_key FK
        int date_key FK
        varchar order_status
        numeric price
        numeric freight_value
        timestamp order_purchase_timestamp
    }

    dim_date {
        int date_key PK
        date full_date
        smallint day_of_month
        varchar day_name
        smallint month_num
        smallint quarter
        smallint year
        boolean is_weekend
    }

    dim_customers {
        serial customer_key PK
        varchar customer_id
        varchar customer_city
        varchar customer_state
        timestamp valid_from
        timestamp valid_to
        boolean is_current
    }

    dim_products {
        serial product_key PK
        varchar product_id UK
        varchar product_category_name
        numeric product_weight_g
    }

    dim_sellers {
        serial seller_key PK
        varchar seller_id UK
        varchar seller_city
        varchar seller_state
    }
```

### Key Features
- `dim_date` auto-populated (2016–2020, ~1,827 rows) via `GENERATE_SERIES`
- `dim_customers` — SCD Type 2 with `valid_from`, `valid_to`, `is_current`
- `fact_orders` — Composite PK (`order_id`, `order_item_id`) for upsert support
- Redshift-compatible (commented `DISTKEY`/`SORTKEY` directives)
- Staging schema for batch upserts

---

## 7. dbt Models (Completed -- 13/13 Tests Passing)

| Model | Type | Strategy | Source | Status |
|-------|------|----------|--------|--------|
| `stg_customers` | Staging | View | `dim_customers` (deduplicated) | Verified |
| `stg_orders` | Staging | View | `fact_orders` (cleaned/cast) | Verified |
| `fct_daily_sales` | Mart | Incremental | Join of stg_orders + stg_customers | Verified |

- **Dual profiles:** `local` (PostgreSQL) / `aws` (Redshift)
- Switchable via `DBT_TARGET` env var
- PostgreSQL mapped to port `5433` to bypass native Windows PG collision
- All 13 data quality tests passed (`not_null`, `accepted_values`, `unique`)

---

## 8. Diagnostic & Verification Tooling

| Script | Lines | Purpose |
|--------|-------|---------|
| [diagnostics.ps1](file:///c:/Users/Omar%20Aly/Downloads/DPro/diagnostics.ps1) | 351 | Full stack diagnostics with 15s timeout per command |
| [bootstrap_pipeline.ps1](file:///c:/Users/Omar%20Aly/Downloads/DPro/bootstrap_pipeline.ps1) | ~100 | Automated pipeline bootstrap |
| [verify_postgres.ps1](file:///c:/Users/Omar%20Aly/Downloads/DPro/verify_postgres.ps1) | ~25 | Query `fact_orders` row count |
| [verify_minio.ps1](file:///c:/Users/Omar%20Aly/Downloads/DPro/verify_minio.ps1) | ~30 | Check `olist-raw` bucket for Parquet files |
| [test_spark_jdbc.ps1](file:///c:/Users/Omar%20Aly/Downloads/DPro/test_spark_jdbc.ps1) | ~35 | Verify Spark JDBC connectivity to SQL Server |
| [download_jars.ps1](file:///c:/Users/Omar%20Aly/Downloads/DPro/download_jars.ps1) | ~45 | Pre-download Spark connector JARs |

### Diagnostics Coverage
The `diagnostics.ps1` script checks 12 areas:
1. Engine liveness (Podman/Docker)
2. Machine status (Podman VM)
3. Container health (all 13 + 4 init)
4. Kafka topics (`olist.orders`, `olist.orders.dlq`)
5. Schema Registry subjects
6. SQL Server data (customers/sellers counts)
7. MongoDB data (products/reviews counts)
8. PostgreSQL star schema (fact_orders, dim_date counts)
9. MinIO health
10. Spark logs (error detection)
11. Producer logs
12. Volumes and env files

---

## 9. Init Scripts

| Script | What It Does |
|--------|-------------|
| [scripts/init_sqlserver.sql](file:///c:/Users/Omar%20Aly/Downloads/DPro/scripts/init_sqlserver.sql) | Creates `olist` DB, `customers`/`sellers` tables, `BULK INSERT` from mounted CSVs |
| [scripts/init_mongodb.py](file:///c:/Users/Omar%20Aly/Downloads/DPro/scripts/init_mongodb.py) | Loads `products` and `reviews` collections into MongoDB |
| [scripts/init_minio.sh](file:///c:/Users/Omar%20Aly/Downloads/DPro/scripts/init_minio.sh) | Creates `olist-raw` and `olist-checkpoints` buckets |
| [scripts/create_kafka_topics.sh](file:///c:/Users/Omar%20Aly/Downloads/DPro/scripts/create_kafka_topics.sh) | Creates `olist.orders` (3 partitions) + `olist.orders.dlq` (1 partition) |

---

## 10. Files Not Yet Active

These files are scaffolded and ready but haven't been executed/tested yet:

| Category | Files |
|----------|-------|
| **Monitoring** | `prometheus.yml`, `alert_rules.yml`, `alertmanager.yml`, `pipeline_dashboard.json` |
| **Orchestration** | `pipeline_dag.py`, `dbt_dag.py`, `monitoring_dag.py` |
| **Tests** | `conftest.py`, `test_producer.py`, `test_stream_processor.py`, `test_quality_checks.py` |
| **CI/CD** | `ci.yml`, `terraform.yml`, `dbt_docs.yml` |
| **Terraform** | `main.tf`, `variables.tf`, `outputs.tf` |

---

## 11. What's Next

> [!IMPORTANT]
> **V1 Completion**: Phase 4 (Monitoring) and Phase 5 (Orchestration) -- see `Plan_finish.md`
> **V2 Enhancements**: Federated Lakehouse -- see `Enhancement_implementation_plan.md`

### V1 -- Phases 4-5 (target May 7)
1. `podman compose --profile monitoring up -d` -- Prometheus, Grafana, Alertmanager
2. Generate Airflow Fernet key, `podman compose --profile orchestration up -d`
3. Final diagnostics and stress test

### V2 -- Enhancements (target May 8)
1. CDC (Debezium + PeerDB), ClickHouse, Grafana LGTM stack
2. Flink, Iceberg, Trino, Kestra
3. Azure Fabric vs Redshift (IaC), ArgoCD, K8s (RKE2/AKS/EKS)
