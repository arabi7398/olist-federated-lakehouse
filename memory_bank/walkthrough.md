# Walkthrough -- Olist Federated Lakehouse Implementation

> **Last Updated:** 2026-05-16  
> **Status:** Phases 1-6 Complete | Phase 4 LGTM Functional Test Pending | Phases 7-8 In Progress

---

## Architecture Overview

```mermaid
graph TB
    subgraph "Data Sources"
        CSV["CSV Files<br/>(6 Olist datasets)"]
        SS["SQL Server 2022<br/>(customers, sellers)"]
        MG["MongoDB 6<br/>(reviews, products)"]
    end

    subgraph "V1: Ingestion Layer"
        P["Producer<br/>(Python + kafka-python)"]
        K["Kafka (KRaft)<br/>confluent 7.5.0"]
        SR["Schema Registry<br/>confluent 7.5.0"]
        DLQ["DLQ Topic<br/>olist.orders.dlq"]
    end

    subgraph "V1: Processing Layer"
        SP["PySpark 3.4.1<br/>Structured Streaming"]
        QC["Quality Checks<br/>Spark Filters + GE"]
    end

    subgraph "V1: Storage Layer"
        MI["MinIO (S3 mock)<br/>Raw Parquet"]
        PG["PostgreSQL 15<br/>Star Schema"]
    end

    subgraph "V2: Federated Lakehouse"
        DEB["Debezium CDC<br/>(SQL + MongoDB)"]
        CH["ClickHouse<br/>Materialized Views"]
        ICE["Iceberg REST<br/>Catalog"]
        TR["Trino Gateway<br/>5+ Catalogs"]
    end

    subgraph "Observability (LGTM)"
        PROM["Prometheus"]
        GR["Grafana"]
        LOK["Loki"]
        TMP["Tempo"]
        ALL["Alloy"]
        AM["Alertmanager"]
    end

    CSV --> P
    P -->|Nested JSON| K
    K --> SP
    SP --> QC
    QC -->|valid| MI
    QC -->|valid| PG
    QC -->|invalid| DLQ
    SS -.->|stream-static join| SP

    K --> DEB
    DEB --> CH
    PG --> TR
    CH --> TR
    ICE --> TR
    SS --> TR
    MG --> TR

    PROM --> GR
    LOK --> GR
    TMP --> GR
    ALL --> LOK
    ALL --> TMP
```

---

## 1. Docker Infrastructure

### V1 Service Inventory (13 containers)

| Container | Image | Ports | Health |
|-----------|-------|-------|--------|
| `olist-kafka` | `confluentinc/cp-kafka:7.5.0` | 9092, 29092 | Healthy |
| `olist-schema-registry` | `confluentinc/cp-schema-registry:7.5.0` | 8081 | Healthy |
| `olist-sqlserver` | `mcr.microsoft.com/mssql/server:2022-latest` | 1433 | Healthy |
| `olist-mongodb` | `mongo:6` | 27017 | Healthy |
| `olist-mongo-express` | `mongo-express:latest` | 8082 | Running |
| `olist-minio` | `minio/minio:latest` | 9000, 9001 | Healthy |
| `olist-postgres` | `postgres:15` | 5432 | Healthy |
| `olist-spark` | `olist-spark` (custom) | 4040, 7077 | Running |
| `olist-producer` | `olist-producer` (custom) | -- | Completed |
| `olist-kafka-init` | `confluentinc/cp-kafka:7.5.0` | -- | Exited(0) |
| `olist-sqlserver-init` | `mcr.microsoft.com/mssql/server:2022-latest` | -- | Exited(0) |
| `olist-mongodb-init` | `python:3.11-slim` | -- | Exited(0) |
| `olist-minio-init` | `minio/mc:latest` | -- | Exited(0) |

### V2 Additional Services (lakehouse profile)

| Container | Image | Purpose |
|-----------|-------|---------|
| `olist-clickhouse` | `clickhouse/clickhouse-server:24.3` | OLAP engine with Materialized Views |
| `olist-trino` | `trinodb/trino:439` | SQL federation gateway |
| `olist-iceberg-rest` | `tabulario/iceberg-rest:1.4.0` | Iceberg catalog REST API |
| `olist-debezium` | `debezium/connect:2.5` | CDC from SQL Server + MongoDB |

### Monitoring Services (monitoring profile)

| Container | Image | Purpose |
|-----------|-------|---------|
| `olist-prometheus` | `prom/prometheus:v2.51.2` | Metrics scraping & alerting |
| `olist-grafana` | `grafana/grafana:10.4.2` | Dashboard & visualization |
| `olist-alertmanager` | `prom/alertmanager:v0.27.0` | Alert routing |
| `olist-loki` | `grafana/loki:3.0.0` | Log aggregation |
| `olist-tempo` | `grafana/tempo:2.4.1` | Distributed tracing |
| `olist-alloy` | `grafana/alloy:v1.3.1` | Telemetry collector (logs + traces) |
| `olist-node-exporter` | `prom/node-exporter:v1.7.0` | System metrics |
| `olist-kafka-exporter` | `danielqsj/kafka-exporter:v1.7.0` | Kafka metrics |

### Docker Compose Configuration
- [docker-compose.yml](file:///c:/Users/Omar%20Aly/Downloads/DPro/docker-compose.yml) -- ~700 lines
- **Profiles:** `monitoring`, `orchestration`, `lineage`, `lakehouse`, `ml`
- **Resource limits:** Applied to all 26+ containers (13GB ceiling)
- **Startup:** Sequential via `scripts/start_sequentially.ps1` to prevent WSL2 crashes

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

[producer/producer.py](file:///c:/Users/Omar%20Aly/Downloads/DPro/producer/producer.py) -- 233 lines

### Features
- **Nested JSON messages** -- Orders with embedded items array
- **Rate limiting** -- Configurable via `--rate` flag (default: 10 msg/s)
- **Loop mode** -- `--loop` flag for infinite replay with timestamp shifting
- **Bad record injection** -- `--inject-bad-records N` for DLQ testing
- **Retry logic** -- Exponential backoff on Kafka connection (5 attempts)

---

## 4. PySpark Stream Processor

[streaming/stream_processor.py](file:///c:/Users/Omar%20Aly/Downloads/DPro/streaming/stream_processor.py) -- 394 lines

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

- **Kafka consumption** with `startingOffsets: earliest` (changed from `latest` for data durability)
- **Stream-static join** with SQL Server customers via JDBC (broadcast join)
- **Two-tier validation**: Spark filters (every batch) + Great Expectations (every 10th)
- **Multi-sink write** via `foreachBatch`: MinIO Parquet + PostgreSQL upsert + DLQ
- **Memory limit**: 2GB to prevent OOM restarts

---

## 5. Star Schema (PostgreSQL)

[warehouse/ddl/create_star_schema.sql](file:///c:/Users/Omar%20Aly/Downloads/DPro/warehouse/ddl/create_star_schema.sql) -- 108 lines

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
```

- `dim_date` auto-populated (2016-2020, ~1,827 rows) via `GENERATE_SERIES`
- `dim_customers` -- SCD Type 2 with `valid_from`, `valid_to`, `is_current`
- `fact_orders` -- Composite PK (`order_id`, `order_item_id`) for upsert support
- Redshift-compatible (commented `DISTKEY`/`SORTKEY` directives)

---

## 6. dbt Models (Phase 3 -- 13/13 Tests Passing)

| Model | Type | Strategy | Source | Status |
|-------|------|----------|--------|--------|
| `stg_customers` | Staging | View | `dim_customers` (deduplicated) | Verified |
| `stg_orders` | Staging | View | `fact_orders` (cleaned/cast) | Verified |
| `fct_daily_sales` | Mart | Incremental | Join of stg_orders + stg_customers | Verified |

- **Dual profiles:** `local` (PostgreSQL) / `aws` (Redshift)
- PostgreSQL mapped to port `5433` to bypass native Windows PG collision
- All 13 data quality tests passed (`not_null`, `accepted_values`, `unique`)
- Re-verified on new hardware (2026-05-12)

---

## 7. Monitoring & Observability (Phase 4 -- Partial)

### Container-Level: VERIFIED
All 8 monitoring containers running healthy.

### Functional-Level: PENDING VALIDATION

| Component | Container Status | Functional Test |
|-----------|-----------------|-----------------|
| Prometheus | Running | Scrape targets active (kafka-jmx, node-exporter, pushgateway) |
| Grafana | Running | Dashboard provisioned (1 panel -- Kafka Message Rate) |
| Alertmanager | Running | 0 active alerts, 4 rules loaded |
| Loki | Running | **NOT TESTED** -- Log ingestion unverified |
| Tempo | Running | **NOT TESTED** -- Trace ingestion unverified |
| Alloy | Running | **NOT TESTED** -- Docker discovery unverified |

### Configuration Files
| File | Purpose |
|------|---------|
| `monitoring/prometheus/prometheus.yml` | 4 scrape jobs |
| `monitoring/prometheus/alert_rules.yml` | 4 alert rules |
| `monitoring/grafana/provisioning/datasources/prometheus.yml` | 3 datasources (Prometheus, Loki, Tempo) |
| `monitoring/grafana/dashboards/olist_pipeline.json` | 1 panel (Kafka Message Rate) |
| `monitoring/alloy/config.alloy` | Docker log discovery + OTLP trace forwarding |
| `monitoring/tempo/tempo.yaml` | Local storage, OTLP gRPC receiver |
| `monitoring/alertmanager/alertmanager.yml` | Slack webhook (placeholder) |

### Known Risk
Alloy relies on `/var/run/docker.sock` for container log discovery. On Podman/WSL2, this path may not exist. May need socket forwarding or file-based scraping.

---

## 8. Orchestration (Phase 5 -- Complete)

- Airflow Webserver + Scheduler running
- DAGs discovered and healthy: `pipeline_dag`, `dbt_dag`, `monitoring_dag`
- CI workflows defined: `ci.yml`, `terraform.yml`, `dbt_docs.yml`
- Fixed: `00_create_airflow_db.sql` for Airflow DB init
- Fixed: DAG unpause requirement before triggering

---

## 9. V2 Federated Lakehouse (Phase 6 -- Complete)

### CDC Pipeline
- **Debezium** connectors for SQL Server + MongoDB
- Change events flow through Kafka to downstream consumers

### OLAP Engine
- **ClickHouse** with Materialized Views consuming from Kafka
- 600k+ records verified in ClickHouse MV

### SQL Federation
- **Trino** federating across 5+ catalogs:
  - PostgreSQL (star schema)
  - ClickHouse (OLAP)
  - Iceberg (lakehouse)
  - SQL Server (source)
  - MongoDB (source)
- Fixed: Container name aliasing (`olist-postgres`, `olist-sqlserver`) for reliable DNS

### Iceberg Lakehouse
- REST catalog configured via `tabulario/iceberg-rest`
- S3-compatible storage via MinIO

---

## 10. Diagnostic & Verification Tooling

| Script | Lines | Purpose |
|--------|-------|---------|
| [diagnostics.ps1](file:///c:/Users/Omar%20Aly/Downloads/DPro/diagnostics.ps1) | 351+ | Full stack diagnostics with 15s timeout per command |
| [start_sequentially.ps1](file:///c:/Users/Omar%20Aly/Downloads/DPro/scripts/start_sequentially.ps1) | ~80 | Layered startup to prevent WSL2 crashes |
| [verify_all_services.ps1](file:///c:/Users/Omar%20Aly/Downloads/DPro/verify_all_services.ps1) | ~120 | Hardened health check with timeout handling |
| [verify_phase4_5.ps1](file:///c:/Users/Omar%20Aly/Downloads/DPro/verify_phase4_5.ps1) | ~400 | Phase 4+5 comprehensive verification |
| [verify_phase6.ps1](file:///c:/Users/Omar%20Aly/Downloads/DPro/verify_phase6.ps1) | ~90 | V2 lakehouse verification |
| [graduation_demo_auto.ps1](file:///c:/Users/Omar%20Aly/Downloads/DPro/scripts/graduation_demo_auto.ps1) | ~100 | One-click automated graduation demo |
| [verify_postgres.ps1](file:///c:/Users/Omar%20Aly/Downloads/DPro/verify_postgres.ps1) | ~25 | Query `fact_orders` row count |
| [verify_minio.ps1](file:///c:/Users/Omar%20Aly/Downloads/DPro/verify_minio.ps1) | ~30 | Check `olist-raw` bucket for Parquet files |
| [bootstrap_pipeline.ps1](file:///c:/Users/Omar%20Aly/Downloads/DPro/bootstrap_pipeline.ps1) | ~100 | Automated pipeline bootstrap |

---

## 11. Documentation & Graduation Artifacts

| File | Type | Purpose |
|------|------|---------|
| `Olist_Project_DEPI_Final.pptx` | PowerPoint | DEPI-branded graduation presentation (10 slides) |
| `Olist_Project_Documentation_Final.docx` | Word | Comprehensive docs with V1/V2 comparison |
| `Olist_Project_Documentation.pdf` | PDF | Technical summary |
| `web/index.html` | HTML | Graduation portal |
| `docs/presentation_outline.md` | Markdown | Presentation content outline |
| `scripts/graduation_demo_manual.md` | Markdown | Manual demo talking points |

---

## 12. Cloud & Infrastructure (Phase 7 -- 40%)

| Component | Status |
|-----------|--------|
| CI/CD workflows (`deploy_local.yml`, `deploy_azure.yml`) | Created |
| AKS Terraform (`terraform/azure/`) | Configured (Standard_B4ms) |
| ArgoCD Application manifest | Created |
| Helm chart (`charts/olist-lakehouse/`) | Boilerplate initialized |
| Complete Helm templates for 26 services | Pending |
| Execute `terraform apply` for AKS | Pending |
| First ArgoCD sync | Pending |

---

## 13. Machine Learning & AI (Phase 8 -- 30%)

| Component | Status |
|-----------|--------|
| JupyterLab & MLflow in docker-compose.yml | Created |
| ML directory structure (`ml/notebooks`, `ml/serving`) | Created |
| Native Llama.cpp Vulkan architecture | Approved |
| Download llama.cpp Windows Vulkan binary | Pending |
| Download Qwen2.5-Coder-3B-Instruct-Q4_K_M.gguf | Pending |
| Refactor FastAPI prediction-api | Pending |
| Train Demand Forecast model | Pending |
| Register model in MLflow | Pending |

---

## 14. Init Scripts

| Script | What It Does |
|--------|-------------|
| [init_sqlserver.sql](file:///c:/Users/Omar%20Aly/Downloads/DPro/scripts/init_sqlserver.sql) | Creates `olist` DB, `customers`/`sellers` tables, `BULK INSERT` from CSVs |
| [init_mongodb.py](file:///c:/Users/Omar%20Aly/Downloads/DPro/scripts/init_mongodb.py) | Loads `products` and `reviews` collections into MongoDB |
| [init_minio.sh](file:///c:/Users/Omar%20Aly/Downloads/DPro/scripts/init_minio.sh) | Creates `olist-raw` and `olist-checkpoints` buckets |
| [create_kafka_topics.sh](file:///c:/Users/Omar%20Aly/Downloads/DPro/scripts/create_kafka_topics.sh) | Creates `olist.orders` (3 partitions) + `olist.orders.dlq` (1 partition) |

---

## 15. Phase 7: Azure Cloud & Helm GitOps

> [!IMPORTANT]
> **Status:** Stage 1, Stage 2, and Stage 3 Complete. Waiting for `terraform apply`.

### Stage 2: Terraform Architecture Refinement
- **Regional Shift**: Migrated deployment from `eastus` to `uaenorth` to resolve strict Student Policy deployment restrictions.
- **Cost Controls**: Hardcoded $15 monthly Azure Budget alerts via `azurerm_consumption_budget_subscription`.
- **Infrastructure Validation**: Successfully validated all 18 resources, including Microsoft Fabric (`F2` capacity) and PostgreSQL Flexible Server.
- **Schema Registry Support**: Explicitly mapped a `_schemas` Kafka topic in the Terraform `azurerm_eventhub` block.

### Stage 3: Helm GitOps Transformation
- **Modular Refactor**: Converted the bloated `docker-compose.yml` into a dynamic Helm chart (`charts/olist-lakehouse`) featuring `core`, `monitoring`, and `orchestration` profiles.
- **Resource Constraints Enforced**: Hardcoded a strict **11GB RAM limit** across all pods (Spark 3GB, Airflow 2GB, DBs 3GB, Monitoring 3GB) to protect the underlying 16GB AKS instance.
- **Init Script Migration**: Dynamically converted DB setup scripts (`init_sqlserver.sql`, `init_mongodb.py`) into Kubernetes ConfigMaps, mounted via `post-install` Jobs.
- **Rendering Success**: Purged all leftover boilerplate `helm create` templates and bypassed local DNS dependency fetching timeouts to achieve a flawless `helm template` validation.

---

## 16. What's Next

> [!IMPORTANT]
> **Immediate**: Execute `terraform apply` to launch the Azure Infrastructure.
> **Then**: Inject Azure credentials into the AKS cluster and perform ArgoCD GitOps deployment.

1. `terraform apply` in `terraform/azure`
2. Configure `azure-lakehouse-secrets` in Kubernetes
3. Run `kubectl apply` for ArgoCD Bootstrap
