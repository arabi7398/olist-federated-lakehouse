# Plan_finish: Final Project Completion (May 5 - May 7)

> [!NOTE]
> **STATUS: COMPLETE (2026-05-09)** -- Phases 4 (Monitoring/LGTM containers) and 5 (Airflow
> Orchestration) were fully deployed and verified. Phase 4 LGTM *functional* testing still pending.

This plan outlines the final steps to complete the Olist Data Engineering project, focusing on
bringing up the Monitoring and Orchestration layers, ensuring all components are integrated,
and delivering a fully verified pipeline.

## User Review Required

> [!IMPORTANT]
> **Fernet Key Generation**: Airflow requires a unique Fernet key for encryption. I will generate this locally and update your `.env` file.
> **Resource Usage**: Running the full stack (Core + Monitoring + Orchestration) will utilize significant RAM (estimated 10-12GB). Ensure your Podman machine has sufficient resources allocated.

## Proposed Timeline

### Day 1: Restore & Monitor (May 5, 2026)
**Goal**: Stabilize the core stack and deploy the observability layer.

1. **Restore Core Stack**:
    - The containers are currently exited. I will run `podman compose up -d` to restore the primary pipeline (Kafka, Spark, Postgres, etc.).
    - Verify health via `.\diagnostics.ps1`.
2. **Deploy Phase 4: Monitoring**:
    - Launch monitoring services: `podman compose --profile monitoring up -d`.
    - **Verify Prometheus**: Access `http://localhost:9090` and check scrape targets (Kafka, Spark).
    - **Verify Grafana**: Access `http://localhost:3000` (Admin/Admin). Ensure the auto-provisioned "Olist Pipeline Dashboard" is receiving data.
    - **Alerting Check**: Verify Alertmanager connectivity.

### Day 2: Orchestrate (May 6, 2026)
**Goal**: Automate the pipeline lifecycle using Airflow.

1. **Airflow Initialization**:
    - Generate `AIRFLOW__CORE__FERNET_KEY`.
    - Update `.env` with the new key.
    - Launch orchestration services: `podman compose --profile orchestration up -d`.
2. **DAG Verification**:
    - Access Airflow UI at `http://localhost:8080`.
    - Unpause and trigger `pipeline_dag` (Spark stream monitor) and `dbt_dag` (hourly transformations).
    - Verify successful task execution and logging.

### Day 3: Verify & Deliver (May 7, 2026)
**Goal**: Final quality assurance and handover.

1. **End-to-End Stress Test**:
    - Run the producer in a loop for 30 minutes.
    - Monitor for backpressure in Kafka and successful upserts in Postgres.
    - Validate that Grafana panels reflect real-time throughput.
2. **Final Diagnostics**:
    - Run a clean, full-stack `.\diagnostics.ps1` report.
3. **Handover**:
    - Update `walkthrough.md` with final screenshots of Grafana and Airflow.
    - Finalize `README.md` with "Full Stack" instructions.

## Verification Plan

### Automated Tests
- `.\diagnostics.ps1`: Full stack health check.
- `dbt test`: Data quality validation.
- `pytest`: Unit and integration tests for producer/processor.

### Manual Verification
- **Grafana**: Confirm "Orders Processed" counter is incrementing.
- **Airflow**: Confirm `dbt_dag` completes without retries.
- **MinIO**: Confirm Parquet partitions exist for May 2026.
