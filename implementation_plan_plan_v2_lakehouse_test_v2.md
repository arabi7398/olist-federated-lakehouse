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
1. Stops the V1 heavy components (`olist-spark`, `olist-producer`) to free up ~2.5GB RAM.
2. Verifies Core infrastructure (Kafka, PostgreSQL, MinIO, SQL Server, MongoDB) is running and healthy.
3. Starts the Lakehouse profile services: `clickhouse`, `trino`, `peerdb`, `flink`, `iceberg-rest`, `kestra`. (Skipping Airflow and Debezium).
4. Starts the `podman-exporter` for hardware metrics.
5. Performs sequential health checks on the newly launched V2 stack to ensure everything is online.

---

### 2. Docker Compose Modifications

#### [MODIFY] [docker-compose.yml](file:///c:/Users/Omar%20Aly/Downloads/DPro/docker-compose.yml)
We will add the required sidecar and configuration adjustments to expose metrics for the V2 stack:
- **Podman Exporter:** Add `prometheus-podman-exporter` to track CPU, RAM, Network I/O, and container up/down state.
- **ClickHouse, Trino, Flink, Kestra:** Adjust configurations (e.g., `config.xml` for ClickHouse, `flink-conf.yaml` for Flink) via volume mounts or environment variables to enable their native `/metrics` or `/prometheus` endpoints.

---

### 3. Monitoring Configuration

#### [MODIFY] [monitoring/alloy/config.alloy](file:///c:/Users/Omar%20Aly/Downloads/DPro/monitoring/alloy/config.alloy)
We will expand the Grafana Alloy configuration to natively scrape all the new endpoints.
Add new `prometheus.scrape` blocks for:
- **ClickHouse:** `olist-clickhouse:9363/metrics`
- **Trino:** `olist-trino:8080/metrics`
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

### Manual Verification
1. Open Grafana and load the new **V2 Lakehouse Overview** dashboard.
2. Verify that CPU, RAM, and I/O metrics are populating for all containers.
3. Execute a cross-catalog query in Trino (e.g., joining Postgres with Iceberg) and verify that the "Running Queries" panel spikes on the dashboard.
4. Trigger a simulated order update in SQL Server and monitor the PeerDB logs and Flink processing metrics.
5. Review the Logs panel to ensure log shipping via Alloy is capturing V2 container logs.
