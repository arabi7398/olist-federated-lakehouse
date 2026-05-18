# Microsoft Fabric Evaluation for Phase 7

Microsoft Fabric is the "next generation" of Azure Data architecture. Using it for your graduation project would provide a massive "WOW" factor for the judge, as it represents the current state-of-the-art in Unified Lakehouse design.

## 1. Access Requirements

> [!IMPORTANT]
> **Tenant-Level Permissions**
> To use Fabric, you need "Fabric" enabled in your Microsoft 365 tenant. 
> - If you have a corporate or university email, your IT admin might have disabled it.
> - If you use a personal Microsoft 365 account, you can enable it yourself.
> - **Trial**: Microsoft offers a **60-day Free Trial** that gives you an **F64 capacity** for free. This is the best way to use it for a project without spending any money.

## 2. Cost Analysis ($15 Budget)

If you don't use the trial and pay for the smallest capacity (**F2**):
- **Cost**: ~$0.36 per hour.
- **6-Hour Run**: **$2.16**.
- **Conclusion**: It fits comfortably within your $15 budget.

## 3. Architecture Impact: Fabric vs. PaaS

| Feature | Option A: Managed PaaS (Recommended) | Option B: Microsoft Fabric (Experimental) |
|---|---|---|
| **Data Lake** | ADLS Gen2 (Manual Setup) | **OneLake** (Automatic, Unified) |
| **Data Warehouse** | Managed PostgreSQL | **Fabric Warehouse** (T-SQL) |
| **Spark Engine** | Spark on AKS (Olist-custom) | **Fabric Spark Notebooks** |
| **Integration** | Standard JDBC/Kafka | **Shortcut** (Seamless cross-source data access) |
| **Setup Complexity** | Low (All in Terraform) | **High** (Requires UI-based workspace setup) |
| **Judge Impression** | "Solid Cloud Engineering" | **"Cutting-Edge Data Architect"** |

## 4. The "Do Not Assume" Check

Using Fabric would require moving your **Spark Processing** and **dbt Transformations** *out* of your Docker/AKS environment and into the **Fabric SaaS Workspace**. 
- You would lose the "Infrastructure as Code" control over your Spark version/configs.
- You would gain a unified UI for the whole pipeline.

## Recommendation

**If you have admin access to a Microsoft 365 tenant or can sign up for a trial**:
Go with **Fabric**. It is the "future" and will impress the judge more than standard managed services.

**If you want a reliable, terraform-only deployment**:
Stick with **Managed PaaS (PostgreSQL + Event Hubs + AKS)**. It is easier to automate and less prone to "Tenant disabled" errors.
