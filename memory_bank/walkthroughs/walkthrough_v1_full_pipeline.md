# Olist Data Pipeline V1: Full End-to-End Verification Guide

This guide summarizes the complete verification process for the V1 pipeline, ensuring every component from ingestion to orchestration is fully functional.

## 1. Core Infrastructure
- **Services:** Kafka, SQL Server, MongoDB, MinIO, PostgreSQL.
- **Verification:**
  - `podman ps` showing all containers healthy.
  - Initialized schemas in SQL Server and MongoDB.
  - Topics created in Kafka with associated DLQs.

## 2. Ingestion & Streaming (Phases 1-2)
- **Producer:** Nested JSON events emitted to Kafka.
- **Spark:** Structured streaming consuming from Kafka, joining with SQL Server, and upserting to PostgreSQL.
- **Data Quality:** Spark filters and Great Expectations checks.
- **Verification:**
  - Check PostgreSQL `fact_orders` count: `.\verify_postgres.ps1`.
  - Check MinIO Parquet files: `.\verify_minio.ps1`.

## 3. Data Warehouse & Transformation (Phase 3)
- **dbt:** Staging and Mart models built on PostgreSQL.
- **Verification:**
  - `dbt run` builds models successfully.
  - `dbt test` passes 13/13 tests.

## 4. Monitoring & Observability (Phase 4)
- **Stack:** Prometheus, Grafana, Alertmanager, Loki, Tempo, Alloy.
- **Verification:**
  - Grafana dashboard 'Olist Pipeline Overview' found at `http://localhost:3000`.
  - Prometheus targets all `up`.

## 5. Orchestration (Phase 5)
- **Airflow:** Webserver and Scheduler managing DAGs.
- **Verification:**
  - `pipeline_dag`, `dbt_dag`, and `monitoring_dag` discovered.
  - Successful execution of `olist_monitoring` DAG.

---
**Status:** 100% Verified and Stable.
