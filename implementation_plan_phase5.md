# Phase 5: The "God Stack" (V2 Lakehouse + LGTM on Docker Compose)

**Goal**: Deploy the *entire* V2 Federated Lakehouse and the LGTM Monitoring stack locally within our existing `docker-compose.yml` setup before attempting any Kubernetes migrations.

## User Review Required

> [!CAUTION]
> **Extreme Resource Limits**
> You are requesting to run ~20 heavy containers simultaneously (Kafka, Spark, Postgres, SQL Server, MongoDB, MinIO, Airflow, ClickHouse, Trino, Debezium, Loki, Tempo, Prometheus, Grafana). 
> **Your Podman machine must be configured with at least 20GB of RAM and 6 vCPUs.** If you do not have this much RAM available, your computer will freeze, or containers will silently crash (OOMKilled).

## Open Questions

> [!IMPORTANT]
> **Did you forget anything?**
> In your original V2 Enhancement Plan, you also mentioned **Apache Flink**, **PeerDB**, and **Kestra**. I have intentionally excluded those from this plan because adding 3 more engines will certainly crash your local machine. Are you okay leaving Flink/PeerDB/Kestra out for now to focus on Trino, ClickHouse, Airflow, and Debezium?

## Proposed Changes

### 1. LGTM Monitoring Layer
#### [MODIFY] [docker-compose.yml](file:///c:/Users/Omar Aly/Downloads/DPro/docker-compose.yml)
- Add **Loki** (Log aggregation).
- Add **Tempo** (Distributed tracing).
- Add **Grafana Alloy** (Telemetry collector to scrape logs/traces).

### 2. Change Data Capture (CDC)
- Add **Debezium Connect** (`debezium/connect`) to the `docker-compose.yml`.
- Create initialization scripts to register MongoDB and SQL Server connectors so changes stream directly into Kafka.

### 3. Data Lakehouse (Iceberg)
- We will configure **Apache Iceberg** to use our existing PostgreSQL database as its JDBC metadata catalog (saving RAM) and MinIO for storage.
- Update the PySpark streaming job to write data into MinIO using the Iceberg table format instead of raw Parquet.

### 4. Analytical Engines
- Add **ClickHouse** to ingest the CDC streams directly from Kafka for real-time MongoDB KPIs.
- Add **Trino** to act as our federated query engine, allowing us to join hot ClickHouse data with cold Iceberg data via SQL.

### 5. Orchestration
- **Apache Airflow** is already defined in our `docker-compose.yml` under the `orchestration` profile! We simply need to create an `airflow-init` service to run DB migrations and create the admin user so it starts cleanly.

## Verification Plan

### Automated Tests
1. Run `docker compose config` to validate the massive YAML structure.
2. `curl localhost:8083/connectors` to verify Debezium is running.

### Manual Verification
1. Spin up the cluster using profiles: `docker compose --profile monitoring --profile orchestration --profile lakehouse up -d`
2. Open Airflow (`localhost:8080`), Grafana (`localhost:3000`), Trino UI (`localhost:8084`), and ClickHouse HTTP interface.
3. Validate memory usage via `podman stats` to ensure the system is stable.
