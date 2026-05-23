# Implementation Plan: V2 Lakehouse Stack Automation & Observability

This plan details how we will safely automate the startup of the V2 Lakehouse stack (while gracefully stopping the V1 components to preserve the 16GB memory budget) and implement comprehensive monitoring for CPU, RAM, I/O, service health, queries, logs, and traces.

## User Review Required

> [!IMPORTANT]
> **Container Metrics Exporter Selection:** The current environment uses Podman on WSL2. Standard `cAdvisor` (which is built into Grafana Alloy) notoriously struggles with rootless Podman and often misidentifies or fails to scrape container stats. Therefore, we still recommend `prometheus-podman-exporter` (a tiny 20MB sidecar) to get highly accurate per-container CPU, RAM, and I/O metrics directly from the Podman API.

## Open Questions
- None! Your feedback resolved the architectural decisions. We are proceeding with **PeerDB** (CDC) and **Kestra** (Orchestration). Airflow and Debezium are disabled. Because we disabled Airflow and Debezium, **we no longer need the StatsD or JMX sidecar exporters!**

## Proposed Changes

---

### 1. Automation Scripts

#### [NEW] [scripts/start_v2_lakehouse.ps1](file:///c:/Users/Omar%20Aly/Downloads/DPro/scripts/start_v2_lakehouse.ps1)
A robust PowerShell script that:
A robust PowerShell script that:
1. Performs a graceful drain of `olist-spark` by sending a `SIGTERM` and waiting for the current micro-batch to complete, then stops `olist-producer` to free up ~2.5GB RAM.
2. Verifies Core infrastructure (Kafka, PostgreSQL, MinIO, SQL Server, MongoDB) is running and healthy.
3. Starts the Lakehouse profile services: `clickhouse`, `trino`, `peerdb`, `flink`, `iceberg-rest`, `kestra`, `dbt`. (Skipping Airflow and Debezium).
4. Starts the newly added exporters (`podman-exporter`, `trino-jmx-exporter`).
5. Performs sequential health checks on the newly launched V2 stack to ensure everything is online.

---

### 2. Docker Compose Modifications

#### [MODIFY] [docker-compose.yml](file:///c:/Users/Omar%20Aly/Downloads/DPro/docker-compose.yml)
We will add the required sidecars and configuration adjustments to expose metrics and integrate the V2 stack:
- **Iceberg REST Catalog:** Explicitly configure the catalog backend to point to PostgreSQL, and the storage layer to point to MinIO.
- **dbt-clickhouse:** Add a `dbt` container using the `dbt-clickhouse` adapter, configured to run as a Kestra-triggered job instead of an always-on service.
- **Podman Exporter:** Add `prometheus-podman-exporter` to track CPU, RAM, Network I/O, and container up/down state.
- **Trino JMX Exporter:** Add a JMX exporter sidecar for Trino, as port 8080 is the REST API, not a Prometheus metrics endpoint.
- **ClickHouse, Flink, Kestra:** Adjust configurations (e.g., `config.xml` for ClickHouse) to enable native `/metrics` endpoints. *Warning: We will verify if Flink is version 1.19+ to determine if the volume mount should target `flink-conf.yaml` or `config.yaml` to ensure the metrics endpoint enables properly.*

---

### 3. Monitoring Configuration

#### [MODIFY] [monitoring/alloy/config.alloy](file:///c:/Users/Omar%20Aly/Downloads/DPro/monitoring/alloy/config.alloy)
We will expand the Grafana Alloy configuration to natively scrape all the new endpoints.
Add new `prometheus.scrape` blocks for:
- **ClickHouse:** `olist-clickhouse:9363/metrics`
- **Trino (via JMX):** `olist-trino-jmx:8081/metrics`
- **Flink:** `olist-flink:9249/metrics`
- **Kestra:** `olist-kestra:8081/prometheus`
- **Container Metrics:** `olist-podman-exporter:9882/metrics`

---

### 4. Grafana Dashboards

#### [NEW] [monitoring/grafana/dashboards/v2_lakehouse_overview.json](file:///c:/Users/Omar%20Aly/Downloads/DPro/monitoring/grafana/dashboards/v2_lakehouse_overview.json)
We will design a brand new, highly customized dashboard targeting the V2 ecosystem.
**Panel Layout:**
1. **Global Health Row:** 
   - V2 Stack Status (Up/Down indicators for each container based on Podman Exporter).
2. **Infrastructure Row (Podman Exporter):** 
   - CPU Usage by Container.
   - RAM Usage by Container.
   - Disk/Network I/O Rate.
3. **Compute & Queries Row (Trino & ClickHouse):** 
   - Active/Running Queries (`trino_running_queries`, `ClickHouseMetrics_Query`).
   - Query Failures & Blocked Queries.
   - Trino Memory Pool Usage.
4. **Streaming & CDC Row (PeerDB & Flink):** 
   - PeerDB CDC Lag Panel (Powered by a Postgres datasource querying PeerDB's internal metadata tables).
   - Flink Checkpoint Duration & Backpressure Status.
   - PeerDB State (Up/Down) and CPU/RAM footprints.
5. **Orchestration Row (Kestra):** 
   - Running vs Pending Executions.
   - Queue Lag.
6. **Logs & Traces Row (Loki & Tempo):** 
   - Live stream of logs filtered to V2 containers (`olist-clickhouse`, `olist-trino`, `olist-flink`, etc.).
   - Error log frequency graph.
   - Tempo Trace search shortcut.

## Verification Plan

### Automated Tests
1. Run `scripts/start_v2_lakehouse.ps1` and verify it successfully transitions the environment from V1 to V2 without OOM crashes.
2. Execute `docker compose exec` commands to query the new metrics endpoints (e.g., `curl localhost:8080/metrics` for Trino) to ensure they are responding.

### Rollback & Recovery
If Podman experiences an Out-Of-Memory (OOM) lockup or the 16GB limit is aggressively breached during this transition, execute the OOM Recovery Guard immediately:
```powershell
wsl --shutdown
podman machine start
.\scripts\start_sequentially.ps1
```

### Manual Verification
1. Open a terminal and run `podman stats --no-stream` to explicitly confirm actual memory consumption is within the 16GB budget before opening the browser.
2. Open Grafana and load the new **V2 Lakehouse Overview** dashboard.
3. Verify that CPU, RAM, and I/O metrics are populating for all containers.
4. Execute a cross-catalog query in Trino (e.g., joining Postgres with Iceberg) and verify that the "Running Queries" panel spikes on the dashboard.
5. Trigger a simulated order update in SQL Server and monitor the PeerDB logs and Flink processing metrics.
6. Review the Logs panel to ensure log shipping via Alloy is capturing V2 container logs.
