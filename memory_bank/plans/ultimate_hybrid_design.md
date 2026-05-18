# Stage 1: The "Ultimate Hybrid" Cloud Architecture

This architecture combines the best of both worlds: **Full DevOps Automation** for the data pipeline and **Cutting-Edge Analytics** for the KPIs and Judge presentation.

## 1. The Architecture Blueprint

We will split the stack into two distinct zones: **The Engine** (Automated via Terraform) and **The Insight** (Fabric Analytics).

### Zone A: The Engine (100% Terraform / AKS / PaaS)
This part is the "Engine" of your Lakehouse. It is fully automated, repeatable, and proves your DevOps skills to the judge.
- **Ingestion**: **Azure Event Hubs** (Kafka compatible).
- **Processing**: **Spark on AKS** (Consumes from Event Hubs, performs joins/cleansing).
- **Storage (DW)**: **Azure Database for PostgreSQL (Flexible Server)**.
- **Orchestration**: **Airflow on AKS**.
- **Observability**: **LGTM Stack on AKS**.

### Zone B: The Insight (Microsoft Fabric SaaS)
This part is the "Face" of your project. It is where the judge sees the final value.
- **Data Connection**: **Mirroring (Preview)**. We will "Mirror" the Managed PostgreSQL directly into a **Fabric Lakehouse** (near real-time sync with 0 code).
- **KPIs & Analytics**: Use **Fabric Spark Notebooks** and **Power BI** to build the final dashboards on top of the mirrored data in **OneLake**.

---

## 2. Budget Compliance ($15 Limit)

| Component | Estimated Cost (6-Hour Run) |
|---|---|
| **AKS Cluster** (1x B4ms) | ~$1.00 |
| **Managed PostgreSQL** (B1ms) | ~$0.12 |
| **Azure Event Hubs** | ~$0.18 |
| **Fabric Capacity** (F2) | ~$2.16 |
| **Total Estimated Run Cost** | **~$3.46 USD** |

**Conclusion**: This fits perfectly within your $15 budget and allows for significant testing time.
