# V2 to Azure Architecture Transition Plan

This document explicitly maps the local Docker-Compose V2 Federated Lakehouse architecture to the Azure Cloud architecture for Phase 7. To ensure zero assumptions are made, this design relies strictly on the infrastructure defined in `terraform/azure/main.tf` and avoids altering existing application source code.

## 1. Compute Mapping (Azure Kubernetes Service)

The local environment relies on `podman` / `docker-compose` managing 26 containers on a single host. In Azure, these will be managed by **Azure Kubernetes Service (AKS)** running on a single `Standard_B4ms` node pool (4 vCPUs, 16GB RAM) to strictly adhere to the $100 budget.

| Component Type | Local Environment | Azure Environment (AKS) |
|---|---|---|
| **Stateless Services** | Docker Containers | **Kubernetes Deployments** |
| (Spark, Trino, Airflow, API) | Handled via Docker restart policies | Managed by K8s ReplicaSets, auto-restarting on failure. |
| **Stateful Services** | Docker Named Volumes | **Kubernetes StatefulSets** |
| (Postgres, Mongo, Kafka, MinIO) | Stored on host filesystem | Backed by Azure Managed Disks via PVCs (`managed-csi`). |
| **Custom Images** | Local Podman Registry | **Azure Container Registry (ACR)** |
| (olist-spark, prediction-api) | Built manually via `podman build` | Built via CI/CD, pushed to ACR, pulled by AKS via IAM Role. |

## 2. Storage & Data Persistence

We will **not** rewrite the PySpark or Trino codebases to use native Azure Blob Storage (`abfs://`), as that violates the "do not assume anything" rule and requires significant code refactoring. 

Instead, the Azure architecture will replicate the exact S3 API topology:
- **Data Lake**: MinIO will run as a StatefulSet on AKS, backed by a 50GB Azure Managed Disk PVC. Spark and Iceberg will continue to write to `s3a://olist-raw` exactly as they do locally.
- **Databases**: PostgreSQL, SQL Server, MongoDB, and ClickHouse will run as StatefulSets.
- **Data Migration**: No local data will be uploaded to the cloud. Upon the first ArgoCD sync, the database Init Containers (e.g., `olist-mongodb-init`, `olist-sqlserver-init`) will run as Kubernetes `Jobs` and automatically re-seed the cloud databases with the baseline mock CSV data.

## 3. Networking & Ingress

The local architecture relies on `localhost` port mapping. In Azure, we must explicitly define how traffic enters the cluster.

- **Internal DNS**: Docker's internal DNS (`http://postgres:5432`) directly translates to Kubernetes CoreDNS. Services will communicate using K8s ClusterIP services (`http://postgres-service:5432`). **Zero configuration changes are required for internal microservice communication.**
- **External Access**: 
  - The `terraform/azure/main.tf` provisions an Azure Network Security Group (NSG) allowing ports `22`, `3000` (Grafana), and `8080` (Airflow).
  - To route external traffic to these pods, we will define Kubernetes **LoadBalancer Services**. 
  - Azure will automatically provision a public IP attached to the AKS cluster for Grafana, Airflow, and the Graduation Web Portal.

## 4. Orchestration & Deployment (GitOps)

The local pipeline relies on manual `podman compose up -d` execution. The Azure environment will transition entirely to a GitOps model.

1. **Packaging**: The entire 26-container `docker-compose.yml` will be translated into a single Helm Chart (`charts/olist-lakehouse`).
2. **Deployment**: ArgoCD will be installed on the AKS cluster.
3. **Synchronization**: ArgoCD will be configured to monitor the `main` branch of the GitHub repository. Whenever the Helm chart is updated in Git, ArgoCD will automatically apply the changes to the AKS cluster.

## 5. Budget Protection Guardrails

A single `Standard_B4ms` node running 24/7 costs ~$120/month, which exceeds the $100 budget.
Because AKS Node Pools cannot be targeted by standard VM `cloud-init.sh` shutdown cronjobs, the Azure design adapts by implementing an external **GitHub Actions Workflow**.

- **Workflow Name**: `aks-auto-shutdown.yml`
- **Schedule**: Cron triggered daily at `02:00 UTC`.
- **Action**: Executes `az aks stop --name olist-aks-cluster --resource-group <rg>` to completely halt compute billing.
- **Recovery**: Executes `az aks start` at `08:00 UTC` to bring the cluster online for development.
