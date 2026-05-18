# Olist Federated Lakehouse -- Task List

> **Last Synced with Current_state.md**: 2026-05-17
> **Active Focus**: Phase 7 Stage 2 Terraform Verification & Stage 3 Execution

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

- [x] **Phase 4: Monitoring & Observability (Container & Functional)**
  - [x] Replaced bulky sidecar containers with Grafana Alloy native scraping (saved ~300MB RAM)
  - [x] Resolved MinIO 401 Unauthorized via public scrape endpoint configuration
  - [x] Resolved MongoDB replica set health loop by programmatic `rs.initiate()`
  - [x] Programmatically generated a 6-row, 21-panel master dashboard (`db_streaming_overview.json`)
  - [x] Built and ran automated panel validator script (`scripts/validate_dashboard_panels.py`) ensuring zero blank panels
  - [x] 21/21 Dashboard panels successfully verified as passing live PromQL queries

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

- [/] **Phase 7: Cloud & Infrastructure Modernization (Hybrid Stack)**
  - [x] Stage 1: Define "Ultimate Hybrid" architecture mapping ($3.46/6-hr run limit)
  - [x] Stage 1: Switch to dedicated branch `feature/phase7-azure-hybrid` for all code PR workflows
  - [x] Stage 2: Upgraded `azurerm` provider block to version `~> 3.116.0` in `main.tf`
  - [x] Stage 2: Added networking config (Postgres dedicated DB subnet) to `main.tf`
  - [x] Stage 2: Added Managed PostgreSQL Flexible Server in `main.tf`
  - [x] Stage 2: Added Managed Azure Event Hubs namespace + hub in `main.tf`
  - [x] Stage 2: Added Managed ADLS Gen2 storage container in `main.tf`
  - [x] Stage 2: Added Microsoft Fabric `F2` Capacity resource in `main.tf`
  - [x] Stage 2: Updated `outputs.tf` to expose clean connection endpoints for the hybrid resources
  - [x] Stage 2: Run `terraform init -upgrade` to pull new providers
  - [x] Stage 2: Run `terraform plan` to execute dry-run audit
  - [x] Stage 3: Restructure `values.yaml` and `Chart.yaml` (monitoring dependencies)
  - [x] Stage 3: Convert `init_sqlserver.sql` and `init_mongodb.py` to Kubernetes ConfigMaps
  - [x] Stage 3: Create `core` profile templates (Schema Registry, SQL Server, MongoDB, Spark, Producer)
  - [x] Stage 3: Create `orchestration` profile templates (Airflow LocalExecutor, dbt CronJob)
  - [x] Stage 3: Run `helm lint` and `helm template` to verify rendering
  - [ ] Stage 3: Execute `terraform apply` for Azure resources
  - [ ] Stage 3: Inject Azure Secret and perform GitOps Sync via ArgoCD on AKS
  - [ ] Stage 3: Compile detailed Graduation Documentation for the presentation jury

---

## Remaining Phases

- [ ] **Phase 8: Machine Learning & AI Integration**
  - [x] Experimental environment (JupyterLab, MLflow)
  - [x] ML directory structure created
  - [ ] Download `llama.cpp` + Qwen2.5 model
  - [ ] Create `scripts/start_llama_server.ps1`
  - [ ] Refactor FastAPI prediction-api to proxy to host Llama server
  - [ ] Train Demand Forecast model (Jupyter)
  - [ ] Register model in MLflow
