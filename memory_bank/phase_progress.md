# Olist Data Pipeline — Phase Progress Tracker

> **Last Updated:** 2026-05-11  
> **Overall Progress:** 6.0 of 6 phases complete (Local Stabilization)

---

## Phase Summary

| # | Phase | Status | Completion |
|---|-------|--------|------------|
| 1 | Data Setup & Core Stack | ✅ Complete | 100% |
| 2 | Streaming Verification | ✅ Complete | 100% |
| 3 | dbt Transformations | ✅ Complete | 100% |
| 4 | Monitoring & Observability | ✅ Complete | 100% |
| 5 | CI/CD & Orchestration | ✅ Complete | 100% |
| 6 | V2 Federated Lakehouse | ✅ Complete | 100% |
| 7 | Cloud & Modernization | 🟡 Queued (PC Migration) | 60% |
| 8 | Machine Learning & AI | 🟡 Queued (PC Migration) | 30% |

---

## 🛑 PC Migration Checkpoint (2026-05-12)
Due to intense memory constraints on the local WSL2/Podman environment causing unexpected container drops, the project repository is being transitioned to a new PC with higher resources. Phases 1-6 are perfectly verified. Phases 7 and 8 will resume immediately post-migration.

---

## Documentation & Task History

- **V1 Pipeline History:**
  - Task List: [task_v1_pipeline.md](file:///c:/Users/Omar%20Aly/Downloads/DPro/memory_bank/tasks/task_v1_pipeline.md)
  - Full Walkthrough: [walkthrough_v1_full_pipeline.md](file:///c:/Users/Omar%20Aly/Downloads/DPro/memory_bank/walkthroughs/walkthrough_v1_full_pipeline.md)
  - Finalization Log: [walkthrough_v1_finalization.md](file:///c:/Users/Omar%20Aly/Downloads/DPro/memory_bank/walkthroughs/walkthrough_v1_finalization.md)
- **V2 Enhancement History:**
  - Implementation Plan: [implementation_plan_v2_lakehouse.md](file:///c:/Users/Omar%20Aly/Downloads/DPro/memory_bank/plans/implementation_plan_v2_federated_lakehouse.md)
  - Active Tasks: [task.md](file:///c:/Users/Omar%20Aly/Downloads/DPro/task.md)

---

## Phase 1: Data Setup & Core Stack ✅

- [x] **Scaffolding** — 54+ files, 24 directories created
- [x] **Mock data** — 6 CSVs in `data/` (customers, orders, items, reviews, products, sellers)
- [x] **Docker Compose** — 13 services defined (Kafka KRaft, Schema Registry, SQL Server, MongoDB, MinIO, PostgreSQL, Spark, Producer + init containers)
- [x] **Spark Dockerfile** — Fixed base image from `bitnami/spark:3.4` → `apache/spark:3.4.1`
  - [x] Connector JARs: Kafka, PostgreSQL JDBC, MSSQL JDBC, Hadoop-AWS, Redshift
  - [x] Python deps: kafka-python, psycopg2-binary, boto3
- [x] **Environment** — `.env` created from `.env.example`, `GEMINI.md` created
- [x] **Podman machine** — Running (`podman-machine-default`)
- [x] **Core containers** — All 13 running healthy
- [x] **Init containers** — Topics created, databases seeded (SQL Server + MongoDB + MinIO buckets)
- [x] **Star schema** — DDL deployed to PostgreSQL (`fact_orders`, `dim_date`, `dim_customers`, `dim_products`, `dim_sellers`)
- [x] **Diagnostics tooling** — `diagnostics.ps1` (351-line full stack diagnostic)
- [x] **Stabilization (2026-05-07)** — Fixed Podman/WSL crash and diagnostic script quoting/variable conflicts.

### Resolved Blockers
| Blocker | Root Cause | Fix |
|---------|-----------|-----|
| Spark image missing | Bitnami removed all tags | Switched to `apache/spark:3.4.1` |
| BuildKit timeouts | Podman on Windows dropping long `curl` | Manual build with `--retry` flags |
| No `.env` file | Only template existed | Copied `.env.example` → `.env` |
| Podman crash | WSL backend exit 0xffffffff | `wsl --shutdown` and machine restart |
| Diag script failure | `$Args` reserved variable conflict | Renamed to `$CommandArgs` |

---

## Phase 2: Streaming Verification ✅

- [x] **Producer execution** — Kafka producer emitting nested JSON to `olist.orders`
  - [x] Nested JSON format (orders + items array)
  - [x] Rate-limited emission (10 msg/s default)
  - [x] Loop mode with timestamp shifting
  - [x] Bad record injection (`--inject-bad-records`)
- [x] **Spark structured streaming** — Consuming from Kafka
  - [x] JSON parsing with defined schema
  - [x] Stream-static join with SQL Server customers table
  - [x] Watermarking (10-minute late data window)
  - [x] Items array explosion into individual rows
- [x] **Data quality** — Two-tier validation
  - [x] Lightweight Spark filters (every batch): null checks, bad record detection
  - [x] Great Expectations (every 10th batch): schema validation, value ranges
- [x] **DLQ routing** — Malformed records → `olist.orders.dlq` Kafka topic
- [x] **MinIO sink** — Partitioned Parquet files in `s3a://olist-raw/orders/` (partitioned by `order_status`)
- [x] **PostgreSQL sink** — `fact_orders` table receiving upserted records via `ON CONFLICT`

### Verification Scripts Created
| Script | Purpose |
|--------|---------|
| [verify_postgres.ps1](file:///c:/Users/Omar%20Aly/Downloads/DPro/verify_postgres.ps1) | Query `fact_orders` count |
| [verify_minio.ps1](file:///c:/Users/Omar%20Aly/Downloads/DPro/verify_minio.ps1) | Check `olist-raw` bucket for Parquet |
| [test_spark_jdbc.ps1](file:///c:/Users/Omar%20Aly/Downloads/DPro/test_spark_jdbc.ps1) | Test Spark JDBC connectivity |

---

## Phase 3: dbt Transformations ✅

> **Completed:** 2026-04-14 | **Conversation:** `af679f6f-a984-45df-964c-b3e9b7fcd517`

- [x] Set up dbt profiles (in-repo `profiles.yml`, PostgreSQL mapped to port 5433)
- [x] Run `dbt debug` to verify connection
- [x] Run `dbt run` -- build staging models
  - [x] `stg_customers.sql` -- Deduplicate customers from `dim_customers`
  - [x] `stg_orders.sql` -- Clean/cast raw orders from `fact_orders`
- [x] Run `dbt run` -- build mart models
  - [x] `fct_daily_sales.sql` -- Incremental daily revenue by state
- [x] Run `dbt test` -- 13/13 data quality tests passed
- [x] **Re-verified (2026-05-07)** — Successfully ran `dbt run` with correct environment mapping.

### Files Ready
| File | Path |
|------|------|
| dbt project config | [dbt_project.yml](file:///c:/Users/Omar%20Aly/Downloads/DPro/warehouse/dbt_project/dbt_project.yml) |
| Profiles | [profiles.yml](file:///c:/Users/Omar%20Aly/Downloads/DPro/warehouse/dbt_project/profiles.yml) |
| stg_customers | [stg_customers.sql](file:///c:/Users/Omar%20Aly/Downloads/DPro/warehouse/dbt_project/models/staging/stg_customers.sql) |
| stg_orders | [stg_orders.sql](file:///c:/Users/Omar%20Aly/Downloads/DPro/warehouse/dbt_project/models/staging/stg_orders.sql) |
| fct_daily_sales | [fct_daily_sales.sql](file:///c:/Users/Omar%20Aly/Downloads/DPro/warehouse/dbt_project/models/marts/fct_daily_sales.sql) |
| Schema tests | [schema.yml](file:///c:/Users/Omar%20Aly/Downloads/DPro/warehouse/dbt_project/models/schema.yml) |

---

## Phase 4: Monitoring & Observability ✅

> **Completed:** 2026-05-09 | **Conversation:** `df4d7364-4ef2-4c39-9c8a-23e597e91870`

- [x] Bring up monitoring profile: `docker compose --profile monitoring up -d`
  - [x] Prometheus (`olist-prometheus` on port 9090)
  - [x] Grafana (`olist-grafana` on port 3000)
  - [x] Alertmanager (`olist-alertmanager` on port 9093)
- [x] Verify Prometheus scrape targets
- [x] Verify Grafana dashboard auto-provisioning
- [x] Review alert rules (KafkaLagHigh, SparkBatchSlow, etc.)
- [x] Test Alertmanager webhook (Slack or mock endpoint)

### Config Files Ready
| File | Path |
|------|------|
| Prometheus config | [prometheus.yml](file:///c:/Users/Omar%20Aly/Downloads/DPro/monitoring/prometheus/prometheus.yml) |
| Alert rules | [alert_rules.yml](file:///c:/Users/Omar%20Aly/Downloads/DPro/monitoring/prometheus/alert_rules.yml) |
| Grafana datasource | [provisioning/datasources/](file:///c:/Users/Omar%20Aly/Downloads/DPro/monitoring/grafana/provisioning/) |
| Grafana dashboard | [pipeline_dashboard.json](file:///c:/Users/Omar%20Aly/Downloads/DPro/monitoring/grafana/provisioning/dashboards/pipeline_dashboard.json) |
| Alertmanager | [alertmanager.yml](file:///c:/Users/Omar%20Aly/Downloads/DPro/monitoring/alertmanager/alertmanager.yml) |

---

## Phase 5: CI/CD & Orchestration ✅

> **Completed:** 2026-05-09 | **Conversation:** `df4d7364-4ef2-4c39-9c8a-23e597e91870`

- [x] Bring up orchestration profile: `docker compose --profile orchestration up -d`
  - [x] Airflow Webserver (`olist-airflow-webserver` on port 8080)
  - [x] Airflow Scheduler (`olist-airflow-scheduler`)
- [x] Generate Fernet key for Airflow (replace placeholder in `.env`)
- [x] Verify DAG discovery and scheduling
  - [x] `pipeline_dag.py` — Health checks + auto-restart
  - [x] `dbt_dag.py` — Hourly dbt run → test → snapshot
  - [x] `monitoring_dag.py` — Kafka, MinIO, PostgreSQL checks
- [x] Run test suite (`pytest`)
- [x] Test failure injection via `make produce-bad`
- [x] Review CI workflows
  - [x] `ci.yml` — Lint + test on PR
  - [x] `terraform.yml` — Plan-only CI, manual apply gate
  - [x] `dbt_docs.yml` — Deploy dbt docs to GH Pages

### Config Files Ready
| File | Path |
|------|------|
| Pipeline DAG | [pipeline_dag.py](file:///c:/Users/Omar%20Aly/Downloads/DPro/orchestration/dags/pipeline_dag.py) |
| dbt DAG | [dbt_dag.py](file:///c:/Users/Omar%20Aly/Downloads/DPro/orchestration/dags/dbt_dag.py) |
| Monitoring DAG | [monitoring_dag.py](file:///c:/Users/Omar%20Aly/Downloads/DPro/orchestration/dags/monitoring_dag.py) |
| CI workflow | [ci.yml](file:///c:/Users/Omar%20Aly/Downloads/DPro/.github/workflows/ci.yml) |
| Terraform workflow | [terraform.yml](file:///c:/Users/Omar%20Aly/Downloads/DPro/.github/workflows/terraform.yml) |
| dbt docs workflow | [dbt_docs.yml](file:///c:/Users/Omar%20Aly/Downloads/DPro/.github/workflows/dbt_docs.yml) |

---

## Infrastructure Overview

```mermaid
    subgraph Sources
        SS[SQL Server<br/>customers/sellers]
        MG[MongoDB<br/>reviews/products]
    end

    subgraph "V1 Pipeline (✅)"
        SS --> P[Producer]
        MG --> P
        P -->|JSON| K[Kafka<br/>KRaft]
        K --> SP[PySpark<br/>Structured Streaming]
        SP -->|Upsert| PG[PostgreSQL<br/>Warehouse]
    end

    subgraph "V2 Federated Lakehouse (✅)"
        SS --> D[Debezium]
        MG --> D
        D --> K
        K --> CH[ClickHouse]
        K --> IB[Apache Iceberg]
        T[Trino Gateway] -- Federate --- PG
        T -- Federate --- CH
        T -- Federate --- IB
    end

    subgraph "Orchestration & Ops"
        AF[Airflow] -.-> SP
        AF -.-> T
        O[LGTM Stack] -.-> K
    end

    subgraph "Phase 8: ML & AI (Planned)"
        J[Jupyter] --> ML[MLflow]
        T --> J
        ML --> FA[FastAPI Inference]
        FA --> CH
    end

    SS -.->|stream-static join| SP

---

## Phase 6: V2 Federated Lakehouse ✅

> **Completed:** 2026-05-11 | **Status:** Graduation Project Ready

- [x] **Resource Optimization** — 13GB hard ceiling applied to 26+ containers
  - [x] Python script `add_limits.py` created for YAML injection
  - [x] JVM heaps tuned for Spark, Kafka, Trino, ClickHouse
- [x] **Data Federation & Lakehouse**
  - [x] Added PeerDB, Flink, Iceberg to `docker-compose.yml`
  - [x] Configured Trino catalogs (PostgreSQL, ClickHouse, Iceberg REST, SQL Server, MongoDB)
  - [x] Established **Real-time CDC** for SQL Server and MongoDB via Debezium
  - [x] Implemented **ClickHouse Materialized Views** for sub-second KPI reporting
  - [x] Verified Trino federated queries across 5+ operational and analytical catalogs
- [x] **Demo Readiness** — Final graduation artifacts created
  - [x] `graduation_demo_auto.ps1` — One-click automated presentation script
  - [x] `graduation_project_portfolio.md` — Full architectural narrative
  - [x] `graduation_cheat_sheet.md` — Operational guide and SQL query catalog
- [x] **Azure Cloud Strategy** — $100 budget protection
  - [x] Terraform for `Standard_B4ms` VM (16GB RAM, 4 vCPU)
  - [x] `cloud-init.sh` for auto-bootstrap and Docker installation
  - [x] Auto-shutdown cron job (02:00 AM) to prevent budget drain

---

## Phase 7: Cloud & Infrastructure Modernization 🟡

> **Status:** Execution | **Target:** Professional Cloud & GitOps

- [x] **CI/CD Automation**
  - [x] Created `deploy_local.yml` for self-hosted continuous deployment
  - [x] Created `deploy_azure.yml` for automated Terraform + GitOps sync
- [x] **Cloud Infrastructure (Terraform)**
  - [x] Upgraded VM strategy to **Azure Kubernetes Service (AKS)**
  - [x] Provisioned **Azure Container Registry (ACR)** for image management
  - [x] Applied `Standard_B4ms` node sizing for budget-conscious scaling
- [x] **GitOps Implementation**
  - [x] Created **ArgoCD Application** manifest (`application.yaml`)
  - [x] Defined K8s/Kustomize directory structure for cloud deployment
- [x] **Graduation Readiness**
  - [x] Built **Graduation Portal** (`web/index.html`) as the primary live demo link
  - [x] Authored **Final Project Preparation** (`Final_project_preparation.md`) for PDF submission
  - [x] Defined 15-minute high-impact demo script for the jury
- [ ] **Modernization Finalization**
  - [ ] Complete Kustomize overlays for all 26 services
  - [ ] Perform first live sync via ArgoCD on AKS

### Phase 8: Machine Learning & AI Integration
- **Status**: 🟡 Queued (Target: May 15)
- **Work Performed**: 
  - Approved Native `llama.cpp` Vulkan architecture.
  - Stabilized local infrastructure with `start_sequentially.ps1`.
  - Fixed Spark data flow (`earliest` offsets).
- **Next Milestone**: Host-native Llama installation on new PC.

### 🛑 PC Migration Checkpoint (2026-05-12)
- **Summary**: Environment fully stabilized and baseline verified. Transitioning to new hardware to support Phase 7 (AKS) and Phase 8 (AI Inference).
- **Primary Script**: `scripts/start_sequentially.ps1`
- **Verification**: `verify_all_services.ps1` (MinIO/Postgres health endpoints fixed).

- [x] **Experimental Environment**
  - [x] Deploy JupyterLab and MLflow tracking server in `docker-compose.yml`
  - [x] Create ML directory structure (`ml/notebooks`, `ml/serving`)
- [ ] **Inference & Serving (Native Host Integration)**
  - [ ] Rewrite FastAPI serving layer (`main.py`) to act as a proxy gateway to host.
  - [ ] Configure host-level `llama-server.exe` with Vulkan acceleration for 3B parameter model.
- [ ] **Predictive Modeling**
  - [ ] Implement Demand Forecasting on Iceberg historical data (Jupyter).
- [ ] **Data Science Lifecycle**
  - [ ] Register Demand Forecast model in MLflow Model Registry.
