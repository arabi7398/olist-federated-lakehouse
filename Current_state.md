# Current State -- 2026-05-06

## Overview
Olist Brazilian E-Commerce end-to-end data pipeline: Kafka -> PySpark -> PostgreSQL/MinIO, with dbt transformations, Airflow orchestration, and Prometheus/Grafana monitoring.

## Completed Milestones
- **Scaffolding** -- 54 files, 24 directories. All components stubbed.
- **Mock data** -- 6 CSVs in `data/` (customers, orders, items, reviews, products, sellers).
- **Streaming processor** -- `streaming/stream_processor.py` (394 lines): Kafka consume -> JSON parse -> validate -> DLQ routing -> MinIO Parquet + PostgreSQL upsert.
- **Star schema** -- `warehouse/ddl/create_star_schema.sql`: `fact_orders`, `dim_date`, `dim_customers`, `dim_products`, `dim_sellers`.
- **dbt models** -- staging + marts defined (stg_customers, stg_orders, fct_daily_sales).
- **Init scripts** -- SQL Server (customers/sellers BULK INSERT), MongoDB (reviews/products), MinIO (buckets).
- **Docker Compose** -- 13 services defined including Kafka KRaft, Schema Registry, SQL Server 2022, MongoDB 6, MinIO, PostgreSQL 15, Spark, Producer.
- **CI/CD** -- 3 GitHub Actions workflows.
- **Terraform** -- AWS skeleton (VPC, MSK, Redshift, S3).
- **Diagnostics** -- `diagnostics.ps1` (ASCII-safe, timeout-safe full stack diagnostic).

## Completed Phases

### Phase 1: Data Setup & Core Stack
- Podman machine running (`podman-machine-default`)
- 13 containers running healthy
- Init scripts completed (topics created, databases seeded)
- Spark image fixed: `bitnami/spark:3.4` -> `apache/spark:3.4.1`
| Phase | Component | Status | Notes |
|-------|-----------|--------|-------|
| 1 | Ingestion | 🟢 **Verified** | Kafka/Producer stable (OverflowError fixed), Schema Registry active |
| 2 | Processing | 🟢 **Verified** | Spark Streaming UPSERTs to PostgreSQL successful (FK constraints relaxed). MinIO Parquet writes succeeding. |
| 3 | DW & Transform | 🟢 **Verified** | Star schema populated (fact_orders > 100 rows). dbt models (`stg_customers`, `stg_orders`, `fct_daily_sales`) running and 13/13 tests passing. |
| 4 | DQ & Testing | 🟡 **Pending** | Great Expectations tests to be configured |
| 5 | Orchestration | 🟡 **Pending** | Airflow DAGs to be configured |

### Phase 2: Streaming Verification
- 🟢 **Verified**: Spark Streaming UPSERTs to PostgreSQL successful (FK constraints relaxed).
- 🟢 **Verified**: Duplicate micro-batch inserts resolved with `dropDuplicates`.
- 🟢 **Verified**: MinIO Parquet writes succeeding.
- Producer `OverflowError` fixed by capping timestamp shifts.
- `dim_date` extended to 2030 to accommodate producer timestamp shifting logic.

### Phase 3: DW & Transform
- 🟢 **Verified**: Star schema populated (`fact_orders` > 100 rows).
- 🟢 **Verified**: dbt models (`stg_customers`, `stg_orders`, `fct_daily_sales`) running.
- 🟢 **Verified**: 13/13 dbt tests successfully passing.

### Phase 3: dbt Transformations
- Installed `dbt-postgres` via virtual environment
- Mapped PostgreSQL to port `5433` to bypass native Windows PG collision
- Validated staging views (`stg_orders`, `stg_customers`)
- Validated incremental mart (`fct_daily_sales`)
- Passed 13 data quality tests (`not_null`, `accepted_values`, `unique`)

## Blockers
- **None** -- all previous blockers resolved.

## Next Steps
- **Phase 4: Monitoring** -- Bring up Prometheus/Grafana/Alertmanager via `--profile monitoring`.
- **Phase 5: CI/Orchestration** -- Bring up Airflow, generate Fernet key, verify DAGs.
- **V2 Enhancements** -- Federated Lakehouse (Debezium, PeerDB, Flink, Iceberg, ClickHouse, Trino, Kestra, LGTM stack, ArgoCD, K8s).

## Key Plans
- `Plan_finish.md` -- V1 completion (Phases 4-5), target May 7
- `Enhancement_implementation_plan.md` -- V2 Federated Lakehouse, target May 8
