# Project Testing Checklist

## 1. Data Setup
- [x] Create `data/` directory
- [x] Download/generate Olist Brazilian E-Commerce dataset (6 CSV files)
- [x] Ensure all required [.csv](file:///C:/Users/Omar%20Aly/Downloads/DPro/data/olist_orders_dataset.csv) files are present in `data/`

## 2. Core Stack Initialization
- [x] Run `docker compose up -d` to bring up core services
  - [x] Podman machine running
  - [x] `DOCKER_HOST` configured (`npipe:////./pipe/podman-machine-default`)
  - [x] Producer image builds successfully
  - [x] **Fix Spark Dockerfile** — switched to `apache/spark:3.4.1`
  - [x] Update [VERSIONS.md](file:///C:/Users/Omar%20Aly/Downloads/DPro/VERSIONS.md) with new Spark image
  - [x] Successfully run `docker compose up -d`
- [x] Verify container health (`docker compose ps`)
- [x] Verify Kafka topics (`olist.orders`, `olist.orders.dlq`)
- [x] Verify MinIO buckets (`olist-raw`, `olist-checkpoints`)
- [x] Verify SQL Server & MongoDB initialization script outputs

## 3. Streaming Logic Verification (Milestone 2)
- [x] Spin up producer to emit a limited batch of records
- [x] Monitor PySpark logs for successful joins, aggregations, and quality checks
- [x] Validate Parquet files in MinIO (`s3a://olist-raw/orders/`)
- [x] Validate data in PostgreSQL (`fact_orders` table)

## 4. Data Warehouse & Transformation (Milestone 3)
- [x] Setup `~/.dbt/profiles.yml` or ensure local dbt profiles match PostgreSQL connection
- [x] Run `dbt run` to build staging and mart models
- [x] Run `dbt test` to ensure data quality meets expectations (13/13 tests passed)

## 5. Monitoring, Orchestration & CI (Milestone 4 & 5)
- [x] Bring up extra services (`--profile monitoring --profile orchestration`)
- [x] Verify Prometheus/Grafana dashboards
- [x] Run test suite (`pytest`)
- [x] (Optional) test failure injection via produce-bad
- [x] Verify Airflow DAGs and Fernet key configuration
