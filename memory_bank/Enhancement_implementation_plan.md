# Enhancement Implementation Plan V2: Federated Lakehouse Architecture

> [!NOTE]
> **STATUS: COMPLETE (2026-05-12)** -- All V2 components (CDC, ClickHouse, Trino, Iceberg) are
> fully deployed and verified on new hardware (16GB). See `memory_bank/phase_progress.md` Phase 6.

**Target**: May 8, 2026 | **Baseline**: Phases 1-3 complete (Kafka->PySpark->PG/MinIO, 13/13 dbt tests)

> Full detailed artifact at: `C:\Users\Omar Aly\.gemini\antigravity\brain\f8e23772-8d35-49cc-80e8-0769005d9f8f\Enhancement_implementation_plan.md`

## Timeline

### Day 1 (May 6): CDC + ClickHouse + Observability
- **Debezium** CDC for SQL Server + MongoDB
- **PeerDB** CDC for PostgreSQL (side-by-side comparison)
- **ClickHouse** real-time OLAP (Kafka engine -> MergeTree)
- **Grafana LGTM Stack**: Alloy collector, Loki (logs), Tempo (traces), Prometheus (metrics), Grafana (dashboards)

### Day 2 (May 7): Flink + Iceberg + Trino + Kestra
- **Apache Flink** true event-driven streaming (parallel to PySpark)
- **Apache Iceberg** open table format on MinIO
- **Trino** federated SQL across Iceberg + ClickHouse + PostgreSQL
- **Kestra** event-driven orchestration alongside Airflow

### Day 3 (May 8): Cloud DWH + GitOps + K8s + Handover
- **Azure Fabric vs AWS Redshift** Terraform IaC comparison (no provisioning)
- **ArgoCD** GitOps continuous delivery
- **K8s manifests**: Kustomize base + overlays for **RKE2 vs AKS vs EKS**
- Documentation, walkthroughs, final verification

## New Services (all under `v2` Docker Compose profile)

| Service | Image | Port |
|---------|-------|------|
| Debezium | debezium/connect:2.4 | 8083 |
| PeerDB | peerdb/peerdb:v0.15 | 3000 |
| ClickHouse | clickhouse/clickhouse-server:23.8 | 8123, 9009 |
| Flink JM | flink:1.18-java11 | 8088 |
| Iceberg REST | tabulario/iceberg-rest:1.4.0 | 8181 |
| Trino | trinodb/trino:435 | 8084 |
| Kestra | kestra/kestra:v0.15.0 | 8085 |
| Grafana Alloy | grafana/alloy:v1.3.1 | 12345, 4317 |
| Loki | grafana/loki:3.0.0 | 3100 |
| Tempo | grafana/tempo:2.4.1 | 3200 |
| ArgoCD | argocd:v2.10.0 | 8086 |

## Enhancement Phases

| # | Phase | Key Components |
|---|-------|---------------|
| 1 | CDC Ingestion | Debezium (SQL Server/MongoDB) + PeerDB (PostgreSQL) |
| 2 | True Streaming | Apache Flink alongside PySpark |
| 3 | Lakehouse Storage | Apache Iceberg + ClickHouse OLAP |
| 3b | Cloud DWH | Azure Fabric vs AWS Redshift (Terraform IaC) |
| 4 | SQL Federation | Trino across Iceberg + ClickHouse + PostgreSQL |
| 5 | Event Orchestration | Kestra alongside Airflow |
| 6 | Observability | Grafana LGTM (Alloy/Loki/Tempo/Prometheus/Grafana) |
| 7 | GitOps | ArgoCD continuous delivery |
| 8 | Kubernetes | Kustomize overlays for RKE2 vs AKS vs EKS |
