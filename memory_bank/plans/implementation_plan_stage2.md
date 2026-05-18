# Phase 7 Stage 2: Terraform Implementation (Ultimate Hybrid)

In this stage, we will update your Terraform configuration to provision the "Ultimate Hybrid" cloud engine. This includes the AKS cluster for compute, and managed services for the data warehouse, ingestion, and analytics layers.

## 1. Provider Upgrade
To use the `azurerm_fabric_capacity` resource, we must upgrade the `azurerm` provider to a recent version.
- **Current Version**: `~> 3.0`
- **Proposed Version**: `~> 3.116.0`

## 2. Infrastructure Components

### A. The Ingestion Layer (Event Hubs)
- **Resource**: `azurerm_eventhub_namespace` & `azurerm_eventhub`
- **Purpose**: Replaces self-hosted Kafka. Provides a Kafka-compatible endpoint for our Python Producer and Spark consumer.

### B. The Storage Layer (ADLS Gen2)
- **Resource**: `azurerm_storage_account` (with `is_hns_enabled = true`)
- **Purpose**: Replaces MinIO. Spark will write Parquet files directly to this Data Lake.

### C. The Warehouse Layer (Managed PostgreSQL)
- **Resource**: `azurerm_postgresql_flexible_server`
- **Purpose**: A managed instance of PostgreSQL. We will "Mirror" this into Microsoft Fabric later.

### D. The Analytics Layer (Fabric)
- **Resource**: `azurerm_fabric_capacity` (SKU: `F2`)
- **Purpose**: The compute power for your Microsoft Fabric workspace, dashboards, and notebooks.

---

## 3. Proposed Changes

### [MODIFY] `terraform/azure/variables.tf`
- Update `location` default to `eastus2` (confirmed Fabric region).
- Add `admin_username` and `admin_password` variables for the databases.

### [MODIFY] `terraform/azure/main.tf`
- Upgrade provider version.
- Add the 4 new managed service resources.
- Configure AKS to use the new ACR and VNet.

## 4. Verification Plan

### Automated Tests
- `terraform init -upgrade`: Verify provider plugins are downloaded.
- `terraform plan`: Verify the pro-rated cost estimate and resource count.

### Manual Verification
- Once `terraform apply` is run, we will use the Azure Portal to verify that the **Fabric Capacity** is active and the **PostgreSQL** server is accessible via the network.
