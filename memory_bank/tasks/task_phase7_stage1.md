# Task Checklist: Phase 7 Stage 1 (Hybrid Stack Definition)

- `[ ]` **1. Branch Management**
  - `[ ]` Create `feature/phase7-azure-hybrid` branch.
  - `[ ]` Ensure all Phase 7 work is committed to this branch for PR submission.

- `[ ]` **2. Hybrid Architecture Design**
  - `[x]` Define Managed vs. AKS component mapping.
  - `[x]` Verify $15 budget feasibility (~$1.50/6-hr run).
  - `[ ]` Create visual architecture diagram for Stage 3 documentation.

- `[ ]` **3. Code Adaptation Prep**
  - `[ ]` Identify ADLS connection strings and SPN (Service Principal) requirements.
  - `[ ]` Identify Event Hubs connection string for Kafka API compatibility.
  - `[ ]` Update `stream_processor.py` for `abfs://` support (branch: `feature/phase7-azure-hybrid`).

- `[x]` **4. Terraform Blueprinting**
  - `[x]` Update `terraform/azure/main.tf` to include:
    - `azurerm_postgresql_flexible_server`
    - `azurerm_eventhub_namespace`
    - `azurerm_storage_account` (HNS enabled for ADLS)
    - `azurerm_fabric_capacity` (F2 SKU)
  - `[ ]` Run `terraform init -upgrade` to download new providers.
  - `[ ]` Run `terraform plan` to verify the budget impact.
