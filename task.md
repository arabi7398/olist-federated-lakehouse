# Olist Federated Lakehouse -- Task List

> **Last Synced with Current_state.md**: 2026-05-16
> **Active Focus**: LGTM Stack Functional Testing

---

## Completed Phases

- [x] **Phase 1: Data Setup & Core Stack**
  - [x] Scaffolding (54+ files, 24 directories)
  - [x] Mock data (6 CSVs)
  - [x] Docker Compose (13 services, 3 profiles)
  - [x] Spark image fix (bitnami -> apache/spark:3.4.1)
  - [x] All 13 containers healthy

- [x] **Phase 2: Streaming Verification**
  - [x] Producer emitting nested JSON to Kafka
  - [x] PySpark consuming, joining, upserting to PostgreSQL
  - [x] DLQ routing for bad records
  - [x] MinIO Parquet sink verified
  - [x] PostgreSQL fact_orders verified

- [x] **Phase 3: dbt Transformations**
  - [x] dbt-postgres installed, profiles configured (port 5433)
  - [x] Staging models (stg_customers, stg_orders) validated
  - [x] Mart models (fct_daily_sales) validated
  - [x] 13/13 data quality tests passing

- [x] **Phase 4: Monitoring & Observability (Container-Level)**
  - [x] Prometheus scrape targets active
  - [x] Grafana health OK, dashboard provisioned
  - [x] Alertmanager running, 0 active alerts
  - [x] LGTM containers (Loki/Tempo/Alloy) running

- [x] **Phase 5: CI/CD & Orchestration**
  - [x] Airflow webserver + scheduler running
  - [x] DAGs discovered and healthy
  - [x] CI workflows defined (ci.yml, terraform.yml, dbt_docs.yml)

- [x] **Phase 6: V2 Federated Lakehouse**
  - [x] Trino federation across 5+ sources
  - [x] CDC pipelines (Debezium SQL Server + MongoDB)
  - [x] ClickHouse Materialized Views (600k+ records)
  - [x] Iceberg REST catalog configured
  - [x] Resource limits applied to all 26+ containers

- [x] **PC Migration & Bootstrapping**
  - [x] Repository cloned to new PC (16GB RAM)
  - [x] Sequential startup script (`start_sequentially.ps1`)
  - [x] Spark memory increased to 2GB, offsets set to `earliest`
  - [x] Full baseline verified via `verify_all_services.ps1`

- [x] **Documentation & Graduation Artifacts**
  - [x] PowerPoint (DEPI template): `Olist_Project_DEPI_Final.pptx`
  - [x] PDF documentation: `Olist_Project_Documentation.pdf`
  - [x] Word documentation (Final): `Olist_Project_Documentation_Final.docx`
  - [x] Graduation Portal: `web/index.html`
  - [x] Automated demo script: `graduation_demo_auto.ps1`

---

## Active Work

- [/] **LGTM Stack Functional Testing**
  - [/] Create test plan (implementation_plan.md)
  - [ ] **Phase 1: Metrics Pipeline**
    - [ ] Verify Prometheus health and scrape targets
    - [ ] Confirm Grafana renders Prometheus queries
    - [ ] Validate Kafka Exporter metrics
  - [ ] **Phase 2: Logs Pipeline**
    - [ ] Verify Loki readiness
    - [ ] Verify Alloy readiness and Docker discovery
    - [ ] Query container logs in Loki (`{container=~".+"}`)
    - [ ] Query Loki via Grafana datasource
  - [ ] **Phase 3: Traces Pipeline**
    - [ ] Verify Tempo readiness
    - [ ] Inject synthetic OTLP trace
    - [ ] Query trace in Tempo by trace ID
    - [ ] Query Tempo via Grafana datasource
  - [ ] **Phase 4: Alerting Pipeline**
    - [ ] Verify Alertmanager health
    - [ ] Confirm alert rules loaded (4 rules)
    - [ ] Check rule evaluation state
  - [ ] **Phase 5: Dashboard Enhancement**
    - [ ] Add Container Log Volume panel (Loki)
    - [ ] Add Service Health panel (Prometheus)
    - [ ] Add Recent Error Logs panel (Loki)
    - [ ] Add Active Alerts panel (Prometheus)
  - [ ] Create automated test script (`scripts/test_lgtm_stack.ps1`)

---

## Remaining Phases

- [ ] **Phase 7: Cloud & Infrastructure Modernization**
  - [x] CI/CD automation (deploy_local.yml, deploy_azure.yml)
  - [x] AKS Terraform configuration
  - [x] ArgoCD application manifest
  - [x] Helm chart initialized (`charts/olist-lakehouse/`)
  - [ ] Complete Helm templates for all 26 services
  - [ ] Execute `terraform apply` for AKS
  - [ ] First ArgoCD sync to AKS

- [ ] **Phase 8: Machine Learning & AI Integration**
  - [x] Experimental environment (JupyterLab, MLflow)
  - [x] ML directory structure created
  - [ ] Download `llama.cpp` + Qwen2.5 model
  - [ ] Create `scripts/start_llama_server.ps1`
  - [ ] Refactor FastAPI prediction-api to proxy to host Llama server
  - [ ] Train Demand Forecast model (Jupyter)
  - [ ] Register model in MLflow
