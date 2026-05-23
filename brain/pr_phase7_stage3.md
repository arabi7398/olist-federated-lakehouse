## Phase 7: Azure Cloud & Helm GitOps Implementation

### Description
This Pull Request finalizes the Azure Hybrid infrastructure design (Stage 2) and the Kubernetes Helm GitOps templating (Stage 3) for the Olist Federated Lakehouse. It successfully resolves the strict Student Policy constraints and prepares the repository for ArgoCD integration.

### Key Changes
1. **Azure Infrastructure Validation (`terraform/azure`)**
   - Shifted the deployment region to `uaenorth` to bypass strict Student Policy limits.
   - Enforced hardcoded Azure Budget alerts ($15/month).
   - Added the explicit `_schemas` Kafka topic to the Event Hubs configuration to support Confluent Schema Registry.
   - Validated the Microsoft Fabric (`F2` capacity) and PostgreSQL Flexible Server definitions.

2. **Modular Helm Chart (`charts/olist-lakehouse`)**
   - Restructured the monolithic architecture into `core`, `monitoring`, and `orchestration` profiles.
   - Hardcoded a strict **11GB RAM limit** across all pods (Spark 3GB, Airflow 2GB) to protect the underlying 16GB AKS instance from OOM crashes.
   - Converted Database Initialization Scripts (`init_sqlserver.sql`, `init_mongodb.py`) into native Kubernetes ConfigMaps to be dynamically mounted by `post-install` hooks.
   - Refactored Airflow to use `LocalExecutor` pointing to Azure Postgres (avoiding Redis overhead).

3. **Memory Bank & Project State**
   - Updated `Current_state.md`, `task.md`, and `phase_progress.md` with Stage 3 completions.
   - Documented local DNS/Networking timeout troubleshooting rules.

### Validation
- [x] `terraform plan` execution successful (18 resources to add).
- [x] `helm lint` execution successful (zero errors).
- [x] `helm template . -f values.yaml > debug.yaml` generated flawless YAML for the custom templates.

### Next Steps
- Execute `terraform apply`.
- Configure `azure-lakehouse-secrets`.
- Trigger ArgoCD bootstrap on the AKS cluster.
