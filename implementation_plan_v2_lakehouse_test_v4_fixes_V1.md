# V2 Lakehouse Test -- V4 Fixes Implementation Plan

> [!NOTE]
> **Context**: The first execution of `start_v2_lakehouse.ps1` on 2026-05-22 revealed three container image pull failures and one critical memory risk. This document captures the root cause analysis, all fixes applied, open risks, and the re-execution plan.

---

## 1. First Run Failure Analysis

On 2026-05-22T02:47, the V2 startup script executed successfully for Steps 1-2 (Spark drain + core DB verification) but failed on three container pulls:

| Container | Image Used | Error | Root Cause |
|-----------|-----------|-------|------------|
| `podman-exporter` | `quay.io/navidys/prometheus-podman-exporter:latest` | `manifest unknown` | The `:latest` tag does not exist on Quay.io for this image. Only explicit version tags like `v1.19.0` are published. |
| `trino-jmx-exporter` | `sscaling/jmx-prometheus-exporter:0.19.0` | `manifest unknown` | The `sscaling` Docker Hub repository does not publish a `0.19.0` tag. The image/tag combination does not exist. |
| `dbt` | `ghcr.io/dbt-labs/dbt-clickhouse:latest` | `403 Forbidden` | `dbt-clickhouse` is a **pip package** (community adapter), not an official container image. No such GHCR repository exists. |

### Observation: Trino Memory Risk

From the `podman stats --no-stream` output captured during the run:

```
olist-trino  50.33%  772.2MB / 786.4MB  98.20%
```

> [!WARNING]
> Trino is consuming **98.2%** of its 786MB memory limit. This is dangerously close to an OOM kill. The current `docker-compose.yml` sets `memory: 750M` but Podman reports a 786.4MB limit (overhead from the container runtime). Trino's JVM heap defaults may need tuning, or the memory limit needs increasing to at least 1GB if the budget allows.

### Observation: Airflow Containers Running

The `podman stats` output also showed three Airflow containers running (`olist-airflow-init`, `olist-airflow-scheduler`, `olist-airflow-webserver`). These are on the `orchestration` profile and were likely started in a previous session. They consume ~210MB combined and should be stopped to reclaim RAM for the V2 stack.

---

## 2. Fixes Applied

### 2.1 Docker Image Fixes

All three images were corrected in [docker-compose.yml](file:///c:/Users/Omar%20Aly/Downloads/DPro/docker-compose.yml):

#### Fix 1: Podman Exporter (Line 513)

```diff
- image: quay.io/navidys/prometheus-podman-exporter:latest
+ image: quay.io/navidys/prometheus-podman-exporter:v1.19.0
```

#### Fix 2: Trino JMX Exporter (Line 681)

```diff
- image: sscaling/jmx-prometheus-exporter:0.19.0
+ image: bitnami/jmx-exporter:1.2.0
```

#### Fix 3: dbt-clickhouse (Lines 763-775)

Replaced the nonexistent GHCR image with a local Dockerfile build:

```diff
- image: ghcr.io/dbt-labs/dbt-clickhouse:latest
-   ...
- command: ["tail", "-f", "/dev/null"]
+ build:
+   context: ./lakehouse/dbt
+   dockerfile: Dockerfile
```

New file created: [lakehouse/dbt/Dockerfile](file:///c:/Users/Omar%20Aly/Downloads/DPro/lakehouse/dbt/Dockerfile)
```dockerfile
FROM python:3.11-slim
RUN pip install --no-cache-dir dbt-clickhouse==1.7.7
WORKDIR /usr/app
ENTRYPOINT ["tail", "-f", "/dev/null"]
```

> [!NOTE]
> The `python:3.11-slim` base image is already approved in [docker_versions.env](file:///c:/Users/Omar%20Aly/Downloads/DPro/docker_versions.env). The `ENTRYPOINT` keeps the container alive as a Kestra-triggered execution host.

### 2.2 Approved Image Registry Update

Added to [docker_versions.env](file:///c:/Users/Omar%20Aly/Downloads/DPro/docker_versions.env):

```env
# -- V2 Lakehouse Exporters
PODMAN_EXPORTER_IMAGE=quay.io/navidys/prometheus-podman-exporter:v1.19.0
JMX_EXPORTER_IMAGE=bitnami/jmx-exporter:1.2.0
DBT_CLICKHOUSE_BASE=python:3.11-slim  # dbt-clickhouse built via Dockerfile
```

### 2.3 Startup Script Rewrite

[start_v2_lakehouse.ps1](file:///c:/Users/Omar%20Aly/Downloads/DPro/scripts/start_v2_lakehouse.ps1) was fully rewritten with the following fixes:

| Issue | Before | After |
|-------|--------|-------|
| Profile flags missing | `docker compose up -d podman-exporter` | `docker compose --profile monitoring up -d podman-exporter` |
| Profile flags missing | `docker compose --profile lakehouse up -d ...` (correct but incomplete service list) | `docker compose --profile lakehouse up -d clickhouse trino peerdb flink iceberg-rest kestra dbt trino-jmx-exporter` |
| Error handling | `$ErrorActionPreference = "Stop"` caused script to abort on first podman stop failure | Changed to `"Continue"` with `2>$null` on non-fatal podman stop calls |
| Container verification | None | Added post-startup loop checking `podman inspect` on key V2 containers |
| Log encoding | Default (risks UTF-16 on Windows) | Explicit `-Encoding ascii` per Scripting Rule #4 |

---

## 3. Current State of All Modified Files

### docker-compose.yml -- V2 Service Inventory

| Service | Image | Profile | Ports | Memory Limit | Status |
|---------|-------|---------|-------|-------------|--------|
| `clickhouse` | `clickhouse/clickhouse-server:23.8` | lakehouse | 8123, 9009 | 750M | Running (92% CPU, 21% RAM) |
| `trino` | `trinodb/trino:435` | lakehouse | 8084:8080 | 750M | Running (98% RAM -- at risk) |
| `trino-jmx-exporter` | `bitnami/jmx-exporter:1.2.0` | lakehouse | 8081:5556 | 128M | Not yet pulled |
| `peerdb` | `ghcr.io/peerdb-io/peerdb-server:stable-v0.36.19` | lakehouse | 3010:3000 | 512M | Profile started |
| `flink` | `flink:1.18-java11` | lakehouse | 8088:8081 | 750M | Profile started |
| `iceberg-rest` | `tabulario/iceberg-rest:latest` | lakehouse | 8181 | 512M | Running |
| `kestra` | `kestra/kestra:v0.15.0` | lakehouse | 8085:8080 | 750M | Profile started |
| `dbt` | `python:3.11-slim` (local build) | lakehouse | None | 256M | Not yet built |
| `podman-exporter` | `quay.io/.../v1.19.0` | monitoring | 9882 | 64M | Not yet pulled |

### config.alloy -- V2 Scrape Targets

| Scrape Job | Target | Port | metrics_path |
|-----------|--------|------|-------------|
| `clickhouse` | `olist-clickhouse:9363` | 9363 | `/metrics` (default) |
| `trino_jmx` | `olist-trino-jmx:8081` | 8081 | `/metrics` (default) |
| `flink` | `olist-flink:9249` | 9249 | `/metrics` (default) |
| `kestra` | `olist-kestra:8081` | 8081 | `/prometheus` |
| `podman_exporter` | `olist-podman-exporter:9882` | 9882 | `/metrics` (default) |

### Grafana Dashboard

[v2_lakehouse_overview.json](file:///c:/Users/Omar%20Aly/Downloads/DPro/monitoring/grafana/dashboards/v2_lakehouse_overview.json) created with 7 panels:
1. CPU Usage by Container (Podman Exporter)
2. RAM Usage by Container (Podman Exporter)
3. Trino Running Queries (JMX via Prometheus)
4. ClickHouse Running Queries (native `/metrics`)
5. PeerDB CDC Lag (Postgres datasource querying `peerdb_stats.peer_slot_size`)
6. Flink Checkpoint Duration (Prometheus)
7. V2 Container Logs (Loki)

---

## 4. Open Questions & Risks

> [!IMPORTANT]
> **Kestra Port Conflict**: Both `kestra` (line 112 in config.alloy) and `trino-jmx-exporter` (line 100) are scraped on port `8081`. However, these are different containers (`olist-kestra:8081` vs `olist-trino-jmx:8081`), so there is no actual conflict on the Docker network. But on the **host**, the JMX exporter maps `8081:5556` and Kestra maps `8085:8080` -- no host port conflict exists.

> [!WARNING]
> **Trino JMX RMI**: The `bitnami/jmx-exporter` sidecar is configured with `SERVICE_URL=service:jmx:rmi:///jndi/rmi://olist-trino:9099/jmxrmi`. For this to work, Trino must have JMX RMI enabled on port `9099`. The default Trino 435 image does **not** expose JMX by default. We will need to add `JAVA_TOOL_OPTIONS=-Dcom.sun.management.jmxremote.port=9099 -Dcom.sun.management.jmxremote.rmi.port=9099 -Dcom.sun.management.jmxremote.authenticate=false -Dcom.sun.management.jmxremote.ssl=false` to the Trino container's environment or via `jvm.config`.

> [!WARNING]
> **Trino Memory at 98%**: Trino is using 772MB out of 786MB. Options:
> 1. Increase the memory limit to `1024M` (requires ~250MB more headroom in the 16GB budget)
> 2. Tune Trino's `query.max-memory-per-node` and JVM heap in `jvm.config`
> 3. Stop the three Airflow containers to reclaim ~210MB

> [!IMPORTANT]
> **Podman Socket Path**: The podman-exporter mounts `/run/podman/podman.sock`. On rootless Podman on WSL2, the actual socket path is typically `/run/user/1000/podman/podman.sock`. If the exporter starts but reports zero containers, this volume mount will need to be corrected.

---

## 5. Re-Execution Plan

### Pre-flight (Manual)

```powershell
# 1. Stop Airflow containers to reclaim ~210MB
podman stop olist-airflow-webserver olist-airflow-scheduler olist-airflow-init

# 2. Verify memory budget
podman stats --no-stream
```

### Execute

```powershell
# 3. Run the fixed startup script
.\scripts\start_v2_lakehouse.ps1
```

### Post-flight Verification

```powershell
# 4. Confirm all V2 containers are running
podman ps --filter "name=olist-" --format "table {{.Names}} {{.Status}}"

# 5. Verify memory is within budget
podman stats --no-stream

# 6. Test metrics and config endpoints
podman exec olist-clickhouse curl -s localhost:9363/metrics | head -5
podman exec olist-trino-jmx curl -s localhost:5556/metrics | head -5
podman exec olist-flink curl -s localhost:9249/metrics | head -5
curl http://localhost:8085/prometheus
curl http://localhost:8181/v1/config

# 7. Open Grafana dashboard
# Navigate to http://localhost:3000 -> Dashboards -> V2 Lakehouse Overview
```

### Rollback / OOM Recovery

If Podman experiences an Out-Of-Memory lockup or the 16GB limit is breached:

```powershell
wsl --shutdown
podman machine start
.\scripts\start_sequentially.ps1
```

---

## 6. End-to-End Pipeline Trace Test

After all V2 containers are verified healthy, execute the full federation trace:

1. **Trigger CDC**: Insert/update a row in SQL Server
2. **Verify PeerDB**: Confirm PeerDB replicates the change directly into ClickHouse (no Kafka intermediary). *Warning: Query `information_schema.tables` where schema is `peerdb_stats` to confirm the actual table and column names before finalizing the CDC lag dashboard panel query.*
3. **Verify ClickHouse**: Query ClickHouse to confirm the new row arrived
4. **Verify Flink**: Check Flink dashboard for checkpoint activity
5. **Verify Iceberg**: Confirm Flink wrote an Iceberg commit to MinIO
6. **Verify Trino Federation**: Execute a cross-catalog JOIN in Trino spanning PostgreSQL and Iceberg
7. **Verify dbt**: Trigger a dbt model refresh via Kestra targeting ClickHouse exclusively (`dbt-clickhouse` adapter)

---

## 7. Agent Training Case: Image Validation

> [!TIP]
> **Antigravity Skill Training Pattern**
> All three first-run failures (`podman-exporter`, `trino-jmx-exporter`, `dbt`) shared the exact same root cause: using a `:latest` or nonexistent tag without validating its existence on the remote registry first. This incident serves as the primary training case for the Antigravity image validation skill. Future agent iterations must proactively parse `docker-compose.yml` against `docker_versions.env` and execute registry API checks before proposing an `up -d` operation.

---

## 7. Files Changed Summary

| File | Action | Description |
|------|--------|-------------|
| [docker-compose.yml](file:///c:/Users/Omar%20Aly/Downloads/DPro/docker-compose.yml) | MODIFIED | Fixed 3 image references, added ClickHouse metrics volume, Flink Prometheus reporter, Iceberg REST env vars, dbt build context, trino-jmx-exporter sidecar, podman-exporter |
| [docker_versions.env](file:///c:/Users/Omar%20Aly/Downloads/DPro/docker_versions.env) | MODIFIED | Added 3 new approved images |
| [lakehouse/dbt/Dockerfile](file:///c:/Users/Omar%20Aly/Downloads/DPro/lakehouse/dbt/Dockerfile) | NEW | dbt-clickhouse container built from python:3.11-slim |
| [lakehouse/clickhouse/metrics.xml](file:///c:/Users/Omar%20Aly/Downloads/DPro/lakehouse/clickhouse/metrics.xml) | NEW | ClickHouse Prometheus endpoint config |
| [monitoring/alloy/config.alloy](file:///c:/Users/Omar%20Aly/Downloads/DPro/monitoring/alloy/config.alloy) | MODIFIED | Added 5 V2 scrape blocks |
| [monitoring/grafana/dashboards/v2_lakehouse_overview.json](file:///c:/Users/Omar%20Aly/Downloads/DPro/monitoring/grafana/dashboards/v2_lakehouse_overview.json) | NEW | 7-panel V2 Lakehouse dashboard |
| [scripts/start_v2_lakehouse.ps1](file:///c:/Users/Omar%20Aly/Downloads/DPro/scripts/start_v2_lakehouse.ps1) | REWRITTEN | Fixed profile flags, error handling, encoding, post-startup verification |
| [staggered_testing_strategy.md](file:///C:/Users/Omar%20Aly/.gemini/antigravity/brain/b54445dd-7a65-4875-aa29-624698f77857/staggered_testing_strategy.md) | MODIFIED | PeerDB direct replication, dbt targets ClickHouse only, E2E trace added |
| [implementation_plan.md](file:///C:/Users/Omar%20Aly/.gemini/antigravity/brain/b54445dd-7a65-4875-aa29-624698f77857/implementation_plan.md) | MODIFIED | Trino JMX port fix, E2E trace in manual verification, rollback section |
