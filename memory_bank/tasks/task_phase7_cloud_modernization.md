# Task Checklist: Phase 7 Cloud & Infrastructure Modernization

- `[ ]` **1. Budget Control Implementation**
  - `[ ]` Create `.github/workflows/aks-auto-shutdown.yml` to automatically stop the AKS cluster at night to protect the $100 budget.

- `[ ]` **2. Terraform Provisioning**
  - `[ ]` Ensure `terraform/azure/main.tf` defines an AKS cluster without autoscaling (fixed to 1 `Standard_B4ms` node).
  - `[ ]` Ensure ACR is correctly linked to AKS.
  - `[ ]` Execute `terraform plan` and `terraform apply`.

- `[ ]` **3. Image Management**
  - `[ ]` Build local custom images (`olist-spark`, `olist-mongodb-init`, `prediction-api`, `web`).
  - `[ ]` Tag images for ACR.
  - `[ ]` Push images to Azure Container Registry.

- `[ ]` **4. Helm Chart Construction**
  - `[ ]` Create `charts/olist-lakehouse/templates/databases/` (Postgres, SQL Server, MongoDB, MinIO, ClickHouse).
  - `[ ]` Create `charts/olist-lakehouse/templates/streaming/` (Kafka, Zookeeper).
  - `[ ]` Create `charts/olist-lakehouse/templates/processing/` (Spark, Trino).
  - `[ ]` Create `charts/olist-lakehouse/templates/observability/` (Alloy, Prometheus, Grafana).
  - `[ ]` Verify templates with `helm lint`.

- `[ ]` **5. GitOps Automation**
  - `[ ]` Install ArgoCD on AKS (`kubectl create namespace argocd`).
  - `[ ]` Create and apply `charts/argocd-application.yaml` pointing to the main Git branch.
  - `[ ]` Verify successful sync of all 26 services in the ArgoCD UI.
