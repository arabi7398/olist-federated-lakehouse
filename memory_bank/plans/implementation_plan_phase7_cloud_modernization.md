# Phase 7 Implementation Plan: Cloud & Infrastructure Modernization

The objective of Phase 7 is to migrate the locally hosted, Docker Compose-based Federated Lakehouse (26+ containers) to a scalable, production-grade cloud environment using **Azure Kubernetes Service (AKS)**, orchestrated via **GitOps (ArgoCD)** and **Helm**.

## Critical Focus Areas

### 1. Cloud Costs & Budget Control
AKS clusters consume cloud credits rapidly. A `Standard_B4ms` node costs ~$120/month if left running 24/7. To protect the $100 Azure Budget constraint (Directive #9), a **GitHub Actions Cron Job** will be created that automatically runs `az aks stop` at midnight and `az aks start` at 8 AM.

### 2. Data Persistence Migration
Moving from local Docker volumes to Kubernetes Persistent Volume Claims (PVCs) means starting with an empty database. The databases will be re-seeded via their respective init containers to match the local development state.

## Proposed Architecture

1. **Infrastructure as Code (Terraform)**:
   - Resource Group, VNet, Subnet, Public IP.
   - Azure Kubernetes Service (AKS) cluster (`Standard_B4ms` node pool).
   - Azure Container Registry (ACR) to store custom Docker images.

2. **Container Registry & Image Management**:
   - Tag and push our custom-built images (`olist-spark`, `olist-mongodb-init`, `prediction-api`, `web`) to the newly provisioned ACR.

3. **Kubernetes Orchestration (Helm)**:
   - Convert the massive `docker-compose.yml` into a unified Helm chart under `charts/olist-lakehouse`.
   - Implement StatefulSets for databases (Postgres, MongoDB, SQL Server, ClickHouse, MinIO).
   - Implement Deployments for stateless services (Spark, Airflow, FastAPI, React Web, LGTM).

4. **GitOps Automation (ArgoCD)**:
   - Install ArgoCD on the AKS cluster.
   - Configure an ArgoCD `Application` that monitors the `main` branch of your GitHub repository.
   - Any changes pushed to GitHub will automatically sync to the AKS cluster.

## Execution Steps

### 1. Cloud Provisioning [Terraform]
#### `terraform/azure/main.tf`
- Ensure AKS node pool auto-scaling is disabled to strictly control costs.
- Add tags for budget tracking.

### 2. Budget Control [GitHub Actions]
#### `.github/workflows/aks-auto-shutdown.yml`
- Create a workflow that uses Azure CLI to shut down the cluster daily to prevent budget overruns.

### 3. Helm Chart Construction [Kubernetes]
#### `charts/olist-lakehouse/templates/*`
- **Databases**: `postgres-statefulset.yaml`, `mongo-statefulset.yaml`, `sqlserver-statefulset.yaml`, `minio-statefulset.yaml`, `clickhouse-statefulset.yaml`.
- **Streaming**: `kafka-statefulset.yaml`, `zookeeper-deployment.yaml`.
- **Processing**: `spark-deployment.yaml`, `trino-deployment.yaml`.
- **Observability**: `lgtm-deployment.yaml` (Alloy, Prometheus, Grafana).

### 4. GitOps Initialization [ArgoCD]
#### `charts/argocd-application.yaml`
- Defines the synchronization path for ArgoCD to pull the Helm chart from the Git repository.

## Verification Plan

### Automated Tests
- Run `terraform plan` to verify the infrastructure footprint and costs before applying.
- Run `helm lint charts/olist-lakehouse` to ensure all Kubernetes manifests are syntactically valid.

### Manual Verification
1. Run `az aks get-credentials` to connect `kubectl` to the new cluster.
2. Verify ArgoCD UI (`kubectl port-forward svc/argocd-server`) to ensure the application syncs successfully and all 26 pods reach a `Running` state.
3. Access the Grafana Dashboard via the cloud Public IP to confirm telemetry is flowing.
