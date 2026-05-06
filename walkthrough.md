# Walkthrough — Olist Data Engineering Project Scaffold

## What Was Accomplished

Scaffolded the **complete project** across all 5 milestones — 47+ files ready for implementation and iterative development.

## Files Created by Milestone

### Milestone 1 — Data Setup (13 files)
| File | Purpose |
|------|---------|
| [docker-compose.yml](file:///c:/Users/Omar%20Aly/Downloads/DPro/docker-compose.yml) | 12 services, 3 optional profiles (monitoring, orchestration, lineage) |
| [.env.example](file:///c:/Users/Omar%20Aly/Downloads/DPro/.env.example) | Environment template for all services |
| [Makefile](file:///c:/Users/Omar%20Aly/Downloads/DPro/Makefile) | Convenience targets (up, down, produce, test, dbt-run) |
| [SETUP.md](file:///c:/Users/Omar%20Aly/Downloads/DPro/SETUP.md) | Step-by-step setup with resource requirements |
| [VERSIONS.md](file:///c:/Users/Omar%20Aly/Downloads/DPro/VERSIONS.md) | Pinned tool/image versions |
| [docker/spark/Dockerfile](file:///c:/Users/Omar%20Aly/Downloads/DPro/docker/spark/Dockerfile) | Custom Spark image with Kafka, JDBC, S3 JARs |
| [docker/producer/Dockerfile](file:///c:/Users/Omar%20Aly/Downloads/DPro/docker/producer/Dockerfile) | Python producer container |
| [docker/airflow/Dockerfile](file:///c:/Users/Omar%20Aly/Downloads/DPro/docker/airflow/Dockerfile) | Airflow with Spark + Slack providers |
| [scripts/init_sqlserver.sql](file:///c:/Users/Omar%20Aly/Downloads/DPro/scripts/init_sqlserver.sql) | DDL + BULK INSERT from mounted CSVs |
| [scripts/init_mongodb.py](file:///c:/Users/Omar%20Aly/Downloads/DPro/scripts/init_mongodb.py) | Load products/reviews into MongoDB |
| [scripts/wait-for-it.sh](file:///c:/Users/Omar%20Aly/Downloads/DPro/scripts/wait-for-it.sh) | TCP readiness checker |
| [scripts/create_kafka_topics.sh](file:///c:/Users/Omar%20Aly/Downloads/DPro/scripts/create_kafka_topics.sh) | Topic creation |
| [producer/producer.py](file:///c:/Users/Omar%20Aly/Downloads/DPro/producer/producer.py) | Enriched producer: nested JSON, `--loop`, `--inject-bad-records` |

### Milestone 2 — PySpark Streaming (4 files)
| File | Purpose |
|------|---------|
| [streaming/stream_processor.py](file:///c:/Users/Omar%20Aly/Downloads/DPro/streaming/stream_processor.py) | Full streaming pipeline: Kafka → parse → validate → MinIO + PostgreSQL upsert + DLQ |
| [streaming/utils.py](file:///c:/Users/Omar%20Aly/Downloads/DPro/streaming/utils.py) | JDBC retry, SparkSession factory, MinIO config |
| [streaming/quality_checks.py](file:///c:/Users/Omar%20Aly/Downloads/DPro/streaming/quality_checks.py) | Two-tier QC: Spark filters (Core) + GE (Advanced) |
| [streaming/requirements.txt](file:///c:/Users/Omar%20Aly/Downloads/DPro/streaming/requirements.txt) | Python dependencies |

### Milestone 3 — Warehouse & dbt (8 files)
| File | Purpose |
|------|---------|
| [warehouse/ddl/create_star_schema.sql](file:///c:/Users/Omar%20Aly/Downloads/DPro/warehouse/ddl/create_star_schema.sql) | Star schema DDL with dim_date auto-population |
| [warehouse/ddl/create_spectrum_schema.sql](file:///c:/Users/Omar%20Aly/Downloads/DPro/warehouse/ddl/create_spectrum_schema.sql) | Redshift Spectrum (Stretch, commented) |
| [warehouse/dbt_project/profiles.yml](file:///c:/Users/Omar%20Aly/Downloads/DPro/warehouse/dbt_project/profiles.yml) | Dual profiles: local (PostgreSQL) / aws (Redshift) |
| [warehouse/dbt_project/models/staging/stg_orders.sql](file:///c:/Users/Omar%20Aly/Downloads/DPro/warehouse/dbt_project/models/staging/stg_orders.sql) | Clean/cast raw orders |
| [warehouse/dbt_project/models/staging/stg_customers.sql](file:///c:/Users/Omar%20Aly/Downloads/DPro/warehouse/dbt_project/models/staging/stg_customers.sql) | Deduplicate customers |
| [warehouse/dbt_project/models/marts/fct_daily_sales.sql](file:///c:/Users/Omar%20Aly/Downloads/DPro/warehouse/dbt_project/models/marts/fct_daily_sales.sql) | Incremental daily revenue by state |
| [warehouse/dbt_project/models/schema.yml](file:///c:/Users/Omar%20Aly/Downloads/DPro/warehouse/dbt_project/models/schema.yml) | Sources, tests, documentation |
| [terraform/](file:///c:/Users/Omar%20Aly/Downloads/DPro/terraform/) | [main.tf](file:///c:/Users/Omar%20Aly/Downloads/DPro/terraform/main.tf), [variables.tf](file:///c:/Users/Omar%20Aly/Downloads/DPro/terraform/variables.tf), [outputs.tf](file:///c:/Users/Omar%20Aly/Downloads/DPro/terraform/outputs.tf), [bootstrap.sh](file:///c:/Users/Omar%20Aly/Downloads/DPro/terraform/bootstrap.sh), [destroy.sh](file:///c:/Users/Omar%20Aly/Downloads/DPro/terraform/destroy.sh) |

### Milestone 4 — Monitoring & Orchestration (9 files)
| File | Purpose |
|------|---------|
| [orchestration/dags/pipeline_dag.py](file:///c:/Users/Omar%20Aly/Downloads/DPro/orchestration/dags/pipeline_dag.py) | Health checks + auto-restart |
| [orchestration/dags/dbt_dag.py](file:///c:/Users/Omar%20Aly/Downloads/DPro/orchestration/dags/dbt_dag.py) | Hourly dbt run → test → snapshot |
| [orchestration/dags/monitoring_dag.py](file:///c:/Users/Omar%20Aly/Downloads/DPro/orchestration/dags/monitoring_dag.py) | Kafka, MinIO, PostgreSQL checks |
| [monitoring/prometheus/prometheus.yml](file:///c:/Users/Omar%20Aly/Downloads/DPro/monitoring/prometheus/prometheus.yml) | Scrape configs |
| [monitoring/prometheus/alert_rules.yml](file:///c:/Users/Omar%20Aly/Downloads/DPro/monitoring/prometheus/alert_rules.yml) | KafkaLagHigh, SparkBatchSlow, etc. |
| [monitoring/grafana/provisioning/](file:///c:/Users/Omar%20Aly/Downloads/DPro/monitoring/grafana/provisioning/) | Auto-provisioned datasource + dashboards |
| [monitoring/alertmanager/alertmanager.yml](file:///c:/Users/Omar%20Aly/Downloads/DPro/monitoring/alertmanager/alertmanager.yml) | Slack webhook alerts |

### Milestone 5 — Tests, CI/CD, Docs (10 files)
| File | Purpose |
|------|---------|
| [tests/conftest.py](file:///c:/Users/Omar%20Aly/Downloads/DPro/tests/conftest.py) | SparkSession + sample data fixtures |
| [tests/test_producer.py](file:///c:/Users/Omar%20Aly/Downloads/DPro/tests/test_producer.py) | Nested JSON, bad records, timestamp shifting |
| [tests/test_stream_processor.py](file:///c:/Users/Omar%20Aly/Downloads/DPro/tests/test_stream_processor.py) | Validation logic with Spark fixtures |
| [tests/test_quality_checks.py](file:///c:/Users/Omar%20Aly/Downloads/DPro/tests/test_quality_checks.py) | GE integration + batch skipping |
| [.github/workflows/ci.yml](file:///c:/Users/Omar%20Aly/Downloads/DPro/.github/workflows/ci.yml) | Lint + test on PR |
| [.github/workflows/terraform.yml](file:///c:/Users/Omar%20Aly/Downloads/DPro/.github/workflows/terraform.yml) | Plan-only CI, manual apply gate |
| [.github/workflows/dbt_docs.yml](file:///c:/Users/Omar%20Aly/Downloads/DPro/.github/workflows/dbt_docs.yml) | Deploy dbt docs to GH Pages |
| [docs/demo_script.md](file:///c:/Users/Omar%20Aly/Downloads/DPro/docs/demo_script.md) | 11-step live demo walkthrough |
| [docs/failure_injection_runbook.md](file:///c:/Users/Omar%20Aly/Downloads/DPro/docs/failure_injection_runbook.md) | 5 failure scenarios with commands |
| [README.md](file:///c:/Users/Omar%20Aly/Downloads/DPro/README.md) | Project overview + quick start |

## Key Design Decisions

1. **Local-first**: MinIO + PostgreSQL mock eliminates AWS costs during development
2. **Docker Compose profiles**: Core services start by default; monitoring/orchestration/lineage are opt-in
3. **Two-tier data quality**: Lightweight Spark filters (every batch) + GE (sampled, every 10th batch)
4. **Idempotent upsert**: PostgreSQL `ON CONFLICT` in `foreachBatch` ensures exactly-once writes
5. **Dual dbt profiles**: Switch between local/AWS with `DBT_TARGET` env var
6. **Timestamp-shifted loops**: Producer replays data with forward-shifted timestamps for infinite demos

## Next Steps

1. **Download the Olist dataset** to [data/](file:///c:/Users/Omar%20Aly/Downloads/DPro/producer/producer.py#54-74) — see [SETUP.md](file:///c:/Users/Omar%20Aly/Downloads/DPro/SETUP.md)
2. `cp .env.example .env && make up` to start the stack
3. `make produce-loop` to begin streaming data
4. Iterate on each milestone incrementally (Core → Advanced → Stretch)
