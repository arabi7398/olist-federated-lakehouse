# Olist Data Pipeline — Phase Progress Tracker

> **Last Updated:** 2026-05-06  
> **Overall Progress:** 3 of 5 phases complete

---

## Phase Summary

| # | Phase | Status | Completion |
|---|-------|--------|------------|
| 1 | Data Setup & Core Stack | ✅ Complete | 100% |
| 2 | Streaming Verification | ✅ Complete | 100% |
| 3 | dbt Transformations | ✅ Complete | 100% |
| 4 | Monitoring & Observability | ⬜ Not Started | 0% |
| 5 | CI/CD & Orchestration | ⬜ Not Started | 0% |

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

### Resolved Blockers
| Blocker | Root Cause | Fix |
|---------|-----------|-----|
| Spark image missing | Bitnami removed all tags | Switched to `apache/spark:3.4.1` |
| BuildKit timeouts | Podman on Windows dropping long `curl` | Manual build with `--retry` flags |
| No `.env` file | Only template existed | Copied `.env.example` → `.env` |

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
- [ ] Review dbt documentation (`dbt docs generate && dbt docs serve`)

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

## Phase 4: Monitoring & Observability ⬜

> **Prerequisites:** Core stack running (✅ met)

- [ ] Bring up monitoring profile: `docker compose --profile monitoring up -d`
  - [ ] Prometheus (`olist-prometheus` on port 9090)
  - [ ] Grafana (`olist-grafana` on port 3000)
  - [ ] Alertmanager (`olist-alertmanager` on port 9093)
- [ ] Verify Prometheus scrape targets
- [ ] Verify Grafana dashboard auto-provisioning
- [ ] Review alert rules (KafkaLagHigh, SparkBatchSlow, etc.)
- [ ] Test Alertmanager webhook (Slack or mock endpoint)

### Config Files Ready
| File | Path |
|------|------|
| Prometheus config | [prometheus.yml](file:///c:/Users/Omar%20Aly/Downloads/DPro/monitoring/prometheus/prometheus.yml) |
| Alert rules | [alert_rules.yml](file:///c:/Users/Omar%20Aly/Downloads/DPro/monitoring/prometheus/alert_rules.yml) |
| Grafana datasource | [provisioning/datasources/](file:///c:/Users/Omar%20Aly/Downloads/DPro/monitoring/grafana/provisioning/) |
| Grafana dashboard | [pipeline_dashboard.json](file:///c:/Users/Omar%20Aly/Downloads/DPro/monitoring/grafana/provisioning/dashboards/pipeline_dashboard.json) |
| Alertmanager | [alertmanager.yml](file:///c:/Users/Omar%20Aly/Downloads/DPro/monitoring/alertmanager/alertmanager.yml) |

---

## Phase 5: CI/CD & Orchestration ⬜

> **Prerequisites:** Full stack running + dbt models verified

- [ ] Bring up orchestration profile: `docker compose --profile orchestration up -d`
  - [ ] Airflow Webserver (`olist-airflow-webserver` on port 8080)
  - [ ] Airflow Scheduler (`olist-airflow-scheduler`)
- [ ] Generate Fernet key for Airflow (replace placeholder in `.env`)
- [ ] Verify DAG discovery and scheduling
  - [ ] `pipeline_dag.py` — Health checks + auto-restart
  - [ ] `dbt_dag.py` — Hourly dbt run → test → snapshot
  - [ ] `monitoring_dag.py` — Kafka, MinIO, PostgreSQL checks
- [ ] Run test suite (`pytest`)
- [ ] Test failure injection via `make produce-bad`
- [ ] Review CI workflows
  - [ ] `ci.yml` — Lint + test on PR
  - [ ] `terraform.yml` — Plan-only CI, manual apply gate
  - [ ] `dbt_docs.yml` — Deploy dbt docs to GH Pages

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
graph LR
    subgraph Sources
        SS[SQL Server<br/>customers/sellers]
        MG[MongoDB<br/>reviews/products]
    end

    subgraph "Ingestion (Phase 1-2 ✅)"
        P[Producer] -->|JSON| K[Kafka<br/>KRaft]
        K --> SP[PySpark<br/>Structured Streaming]
        SP -->|invalid| DLQ[DLQ Topic]
    end

    subgraph "Storage (Phase 1-2 ✅)"
        SP -->|Parquet| MI[MinIO<br/>S3 mock]
        SP -->|Upsert| PG[PostgreSQL<br/>Redshift mock]
    end

    subgraph "Transform (Phase 3 ⬜)"
        PG --> DBT[dbt<br/>staging + marts]
    end

    subgraph "Observe (Phase 4 ⬜)"
        PR[Prometheus] --> GR[Grafana]
        PR --> AL[Alertmanager]
    end

    subgraph "Orchestrate (Phase 5 ⬜)"
        AF[Airflow] --> SP
        AF --> DBT
    end

    SS -.->|stream-static join| SP
```
