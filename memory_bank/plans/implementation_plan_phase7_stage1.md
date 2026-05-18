# Phase 7 Implementation Plan: Three-Stage Azure Modernization

This plan breaks Phase 7 into three distinct stages to ensure budget compliance ($15 USD limit), architectural precision, and judge-ready documentation.

## Stage 1: Hybrid Stack Definition ($15 Budget Engineering)

To demonstrate enterprise cloud mastery while staying under $15 for a 6-hour test, we will deploy a **Hybrid "Lean" Cloud Architecture**. We will replace high-maintenance V2 components with Azure Managed Services where it provides the most "visual impact" for the judge, while keeping heavy-compute nodes on AKS.

### 1. Service Mapping

| Component | Choice | Reason |
|---|---|---|
| **Data Warehouse** | **Azure Database for PostgreSQL** (Flexible Server, B1ms) | Demonstrates managed DB integration. Cost: ~$0.02/hr. |
| **Data Lake** | **Azure Data Lake Storage Gen2 (ADLS)** | Replaces MinIO. Demonstrates native cloud storage. Cost: Negligible. |
| **Message Bus** | **Azure Event Hubs** (Kafka API) | Replaces self-hosted Kafka. Proves Kafka compatibility. Cost: ~$0.03/hr. |
| **Compute Engine** | **Azure Kubernetes Service (AKS)** (1x `Standard_B4ms`) | Hosts the "Engine" (Spark, Trino, ClickHouse, Airflow, LGTM). Cost: ~$0.17/hr. |
| **Source DBs** | **Containers on AKS** (SQL Server, MongoDB) | Managed SQL/Cosmos are too expensive for a $15 budget. |
| **Orchestration** | **Containers on AKS** (Airflow) | Managed Airflow (MWAA/ADF) has high minimum hourly costs. |

**Total Estimated Cost (6 Hours): ~$1.50 USD** (Well under the $15 limit).

---

## Stage 2: Terraform Implementation & Verification

### 1. Infrastructure as Code (Terraform)
- Provision the Hybrid Stack:
  - AKS Cluster (Fixed 1 node pool).
  - Azure Container Registry (ACR).
  - Azure Database for PostgreSQL Flexible Server.
  - Azure Event Hubs Namespace + Hub (`olist.orders`).
  - Storage Account (ADLS Gen2) + Container (`raw`).

### 2. Custom Image Build & Push
- Build `olist-spark-azure` (with `hadoop-azure` and `azure-storage` JARs).
- Build `prediction-api`, `web`, and `lgtm-alloy`.
- Push to ACR.

---

## Stage 3: Operation & Judge-Ready Documentation

### 1. Full Stack Operation
- Install **ArgoCD** on AKS.
- Deploy the **Helm Chart** (`charts/olist-lakehouse`) updated for the Hybrid Stack.
- Verify end-to-end flow: `Producer -> Event Hubs -> Spark -> PostgreSQL (Managed)`.
- Verify Trino federation across Managed Postgres + AKS ClickHouse + ADLS.

### 2. Graduation Documentation
- **Technical Deep-Dive**: "From Local to Hybrid Cloud" — A 10-page document for the judge.
- **Architecture Diagram**: Explicitly showing the data flow across managed vs. self-hosted services.
- **Cost Analysis Report**: Proving the $1.50/run efficiency.
- **Observability Report**: Grafana screenshots showing cloud-native metrics.
