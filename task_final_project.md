# Task Checklist -- Jury Presentation Day (2026-05-22)

## V1 Core Pipeline Verification
- [x] Start core databases (Kafka, Postgres, MongoDB, SQL Server, MinIO)
- [x] Start Schema Registry and database init containers
- [x] Start PySpark Structured Streaming
- [x] Start Python Producer (326K+ messages sent)
- [x] Verify fact_orders in PostgreSQL (103+ records)
- [x] Verify Parquet partitions in MinIO

## V2 Federated Lakehouse Verification
- [x] Start ClickHouse, Trino, Iceberg REST
- [x] Start PeerDB CDC, Flink, Kestra, dbt
- [x] Start Trino JMX exporter, Podman exporter
- [x] Verify Trino federation: SHOW CATALOGS (6 catalogs confirmed)
- [x] Verify container memory budget (~4.7GB / 14GB)

## LGTM Monitoring Stack
- [x] Start Prometheus, Loki, Tempo, Alertmanager, Node Exporter, Pushgateway
- [x] Start Grafana, Alloy, Kafka Exporter
- [x] Verify Prometheus UP
- [x] Verify Grafana UP
- [x] Verify Alloy UP
- [x] Validate dashboard panels (20/29 passing)
- [x] Document 9 blank panel root causes (non-blocking)

## Documentation & Artifacts
- [x] Create Olist_Architecture_Documentation.md (V1/V2 diagrams + tech shift)
- [x] Create Component_Deep_Dive.md (all components explained)
- [x] Create final_demo_design.md (full flow + jury script)
- [x] Create Verification_Scripts_Guide.md (all scripts documented)
- [x] Update Current_state.md (authoritative status)
- [x] Update memory_bank/phase_progress.md
- [x] Update memory_bank/conversation_history.md
- [x] Update task.md

## Remaining (Post-Jury)
- [ ] Azure terraform apply (AKS + Event Hubs + PostgreSQL Flexible)
- [ ] Helm chart deployment to AKS
- [ ] Phase 8: AI Layer (Llama.cpp + FastAPI)
- [ ] Fix 9 blank Grafana panels (requires rootful Podman, Flink port exposure)
