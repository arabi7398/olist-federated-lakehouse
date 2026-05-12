# Current State -- 2026-05-12

## Overview
Olist Brazilian E-Commerce Federated Lakehouse: V1 and V2 pipelines are structurally complete and successfully verified using a new **Staggered Startup** strategy. The project is fully prepared for migration to a higher-spec PC to resolve the WSL2 memory constraints. Phase 7 (AKS Cloud Modernization) and Phase 8 (Native Llama.cpp AI Inference) are the remaining focal points for the new hardware.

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
- **Diagnostics** -- `diagnostics.ps1` (ASCII-safe, timeout-safe full stack diagnostic). **Updated 2026-05-07** to fix Podman/Windows compatibility issues.

## Completed Phases

### Phase 1: Data Setup & Core Stack
- Podman machine running (`podman-machine-default`)
- 13 containers running healthy
- Init scripts completed (topics created, databases seeded)
- Spark image fixed: `bitnami/spark:3.4` -> `apache/spark:3.4.1`
| Phase | Component | Status | Notes |
|-------|-----------|--------|-------|
| 1 | Ingestion | 🟢 **Verified** | Kafka/Producer stable, Schema Registry active |
| 2 | Processing | 🟢 **Verified** | Spark Streaming UPSERTs to PostgreSQL successful. MinIO Parquet writes succeeding. |
| 3 | DW & Transform | 🟢 **Verified** | Star schema populated. dbt models running and 13/13 tests passing. |
| 4 | DQ & Testing | 🟢 **Verified** | Monitoring stack (Prometheus/Grafana) active and verified. |
| 5 | Orchestration | 🟢 **Verified** | Airflow DAGs loaded and verified. |
| 6 | V2 Lakehouse | 🟢 **Verified** | CDC (SQL/Mongo), ClickHouse MVs, and Trino federation stabilized. |
| 7 | Cloud & GitOps | 🟡 **Queued** | Terraform updated to AKS. Awaiting execution on new PC. |
| 8 | Machine Learning | 🟡 **Queued** | Native Windows `llama.cpp` (Vulkan) architecture approved. Awaiting execution. |

### Phase 2: Streaming Verification
- 🟢 **Verified**: Spark Streaming UPSERTs to PostgreSQL successful.
- 🟢 **Verified**: Duplicate micro-batch inserts resolved with `dropDuplicates`.
- 🟢 **Verified**: MinIO Parquet writes succeeding.
- Producer `OverflowError` fixed by capping timestamp shifts.
- `dim_date` extended to 2030 to accommodate producer timestamp shifting logic.

### Phase 3: DW & Transform
- 🟢 **Verified**: Star schema populated (`fact_orders` > 100 rows).
- 🟢 **Verified**: dbt models (`stg_customers`, `stg_orders`, `fct_daily_sales`) running.
- 🟢 **Verified**: 13/13 dbt tests successfully passing.

### Stabilization (2026-05-07)
- 🟢 **Verified**: Stack recovered after Podman/WSL crash (`wsl --shutdown` procedure).
- 🟢 **Verified**: `diagnostics.ps1` fixed (reserved variable `$Args` renamed, nested quoting resolved).
- 🟢 **Verified**: End-to-end pipeline running (Producer -> Kafka -> Spark -> PG/MinIO -> dbt).

### Phase 4: Monitoring
- 🟢 **Verified**: Prometheus, Grafana, and Alertmanager deployed successfully.
- 🟢 **Verified**: Docker images synced with `docker_versions.env` to resolve access denied registry errors.

### Phase 5: Orchestration
- 🟢 **Verified**: Airflow webserver and scheduler deployed successfully.
- 🟢 **Verified**: Fernet and Webserver Secret keys correctly populated in `.env`.
- 🟢 **Verified**: `pipeline_dag.py` Slack provider import removed to fix loading errors in the base Airflow image.

## Stabilization & Migration Prep (2026-05-12)
- 🟢 **Verified**: `scripts/start_sequentially.ps1` implemented to solve WSL2 OOM crashes via layered startup.
- 🟢 **Verified**: Spark `startingOffsets` updated to `earliest` to ensure 150k+ historical messages are processed into Postgres/MinIO.
- 🟢 **Verified**: `verify_all_services.ps1` updated with correct MinIO health endpoints.
- 🟢 **Verified**: Memory usage stabilized under 2GB for core services via strict `docker-compose` limits.

## Blockers
- **Hardware Limitations (Current)** -- Local machine WSL2 backend frequently crashes under full load. 
- **Resolution** -- Migrating to new PC. Local baseline is verified and ready.

## Next Steps (On New PC)
- **1. Environment Bootstrapping** -- Run `scripts/start_sequentially.ps1` to wake the full stack safely.
- **2. Phase 8 AI Layer** -- Install `llama.cpp` natively and route traffic from Docker to the Host.
- **3. Phase 7 Cloud GitOps** -- Execute the first ArgoCD sync to Azure AKS.

## Key Plans
- `Plan_finish.md` -- V1 completion (Phases 4-5)
- `Enhancement_implementation_plan.md` -- V2 Federated Lakehouse
- `conversation_checkpoint_20260512.md` -- Migration summary & decisions walkthrough.
