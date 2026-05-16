# Architectural Comparison: Fully Managed Azure vs. Self-Hosted AKS (V2)

Transitioning the Olist Federated Lakehouse from a self-hosted Kubernetes (AKS) cluster to **Fully Managed Azure Services (PaaS/SaaS)** is highly feasible and represents the ultimate form of enterprise cloud modernization. However, it fundamentally alters the cost structure, operational model, and code base.

Below is a direct component-by-component comparison, followed by an evaluation of the pros, cons, and budget implications.

## 1. Component Mapping

| V2 Component (Self-Hosted on AKS) | Fully Managed Azure Alternative | Migration Effort |
|---|---|---|
| **Kafka (KRaft)** | **Azure Event Hubs** (Kafka API Compatible) | **Low**: Change connection strings. Event Hubs exposes a Kafka endpoint. |
| **MinIO (S3 Data Lake)** | **Azure Data Lake Storage Gen2 (ADLS)** | **Medium**: Refactor Spark/Trino to use `abfs://` instead of `s3a://`. |
| **PySpark Streaming** | **Azure Databricks** or **Synapse Spark Pools** | **Low**: Spark code is mostly portable. |
| **PostgreSQL (DW)** | **Azure Database for PostgreSQL (Flexible Server)** | **Low**: Standard JDBC connection update. |
| **SQL Server (Source)** | **Azure SQL Database** | **Low**: Standard JDBC connection update. |
| **MongoDB (Source)** | **Azure Cosmos DB for MongoDB** | **Low**: Cosmos DB exposes a MongoDB-compatible wire protocol. |
| **Airflow Orchestration** | **Azure Data Factory (Managed Airflow)** | **Low**: ADF natively supports running Apache Airflow DAGs. |
| **Trino & ClickHouse** | **Azure Synapse Analytics (Serverless SQL)** | **High**: Synapse uses T-SQL over Parquet/Delta, requiring a rewrite of Trino federation logic. |
| **Debezium CDC** | **Azure Synapse Link** or **Event Hubs Connect** | **High**: Moving away from Debezium requires using native Azure CDC mechanisms. |
| **LGTM Observability** | **Azure Monitor & Log Analytics** | **High**: Scrapping Grafana/Prometheus in favor of KQL queries and Azure native dashboards. |

---

## 2. Advantages of Fully Managed Services

1. **Zero Infrastructure Maintenance**: No Kubernetes nodes to manage, patch, or upgrade. No Persistent Volume Claim (PVC) capacity planning.
2. **Infinite Auto-Scaling**: Services like Azure Databricks and Serverless SQL Pools scale dynamically based on workload and scale down to zero when idle.
3. **Enterprise SLA**: High availability, automated backups, and point-in-time recovery are built-in for Cosmos DB, Azure SQL, and PostgreSQL.
4. **Native Security**: Deep integration with Azure Active Directory (Entra ID) for IAM, rather than managing manual database credentials.

---

## 3. Disadvantages & Blockers

> [!WARNING]
> **The $100 Budget Constraint (Directive #9)**
> A fully managed architecture **cannot** survive on a $100/month budget. 
> - **Cosmos DB**, **Azure SQL**, and **PostgreSQL Flexible Server** each carry minimum monthly baseline costs.
> - **Azure Databricks** compute costs rack up quickly during streaming jobs. 
> - **Event Hubs** charges per throughput unit.
> 
> In contrast, the **Self-Hosted AKS V2 Architecture** packs all 26 components onto a single $120/month `Standard_B4ms` node, which easily fits the $100 budget when using an auto-shutdown schedule (stopping the cluster 12 hours a day reduces the cost to ~$60/month).

> [!CAUTION]
> **Vendor Lock-In**
> The current V2 Lakehouse is 100% open-source and cloud-agnostic. It runs exactly the same on your local Windows PC, AWS, or Azure. Moving to Synapse Link, Cosmos DB, and Azure Monitor tightly couples the codebase to the Microsoft ecosystem.

---

## 4. 6-Hour Testing Cost Breakdown

If the environment is strictly provisioned, tested for **6 hours**, and then completely destroyed (Resource Group deleted), the cost profile changes drastically. Both architectures will easily fit under the $100 budget constraint.

### Option A: Self-Hosted AKS (V2)
| Service | Estimated Hourly Rate | Cost for 6 Hours |
|---|---|---|
| AKS Node (`Standard_B4ms`) | ~$0.166 / hr | $1.00 |
| AKS OS Disk (128GB) | Pro-rated | $0.20 |
| Load Balancer / Public IPs | ~$0.050 / hr | $0.30 |
| **Total AKS Cost** | | **~$1.50** |

### Option B: Fully Managed Services
| Managed Service | Equivalent Size | Estimated Hourly Rate | Cost for 6 Hours |
|---|---|---|---|
| **Azure Event Hubs** | Standard (1 TU) | ~$0.06 / hr | $0.36 |
| **Azure Databricks** | 1 Driver + 2 Workers (`DS3_v2`) | ~$1.59 / hr (Compute + DBUs) | $9.54 |
| **Azure SQL DB** | Serverless (1 vCore) | ~$0.14 / hr | $0.84 |
| **Azure Cosmos DB** | Provisioned (400 RU/s) | ~$0.01 / hr | $0.06 |
| **Azure PostgreSQL** | Flexible Server (`B2ms`) | ~$0.06 / hr | $0.36 |
| **Synapse Serverless** | Data Scanned (Est. 10GB) | $5.00 per TB scanned | $0.05 |
| **ADF & ADLS Gen2** | Pipeline Runs + Storage | Usage based | ~$0.50 |
| **Total Managed Cost** | | | **~$11.71** |

> [!CAUTION]
> **The Danger of Forgetting to Delete**
> While $12 is incredibly cheap for a 6-hour test of an enterprise data stack, if you forget to delete the Azure Resource Group after the 6 hours, the Managed Services stack will accumulate over **$1,100 per month**, instantly blowing past your $100 limit.

---

## 5. Recommendation for Phase 7

If the goal of this graduation project is to demonstrate **Cloud-Agnostic Infrastructure as Code and Kubernetes Mastery**, you should stick to the **Self-Hosted AKS** route. It proves you can orchestrate complex, heavy-weight distributed systems (Spark, Kafka, Trino) on raw Kubernetes.

If the goal is to demonstrate **Modern Enterprise Cloud Architecture**, then moving to Managed Services (Databricks, ADLS, Cosmos DB) is the industry standard—but we must officially drop the $100 budget constraint.
