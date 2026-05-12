# Implementation Plan - Phase 7: Cloud & Infrastructure Modernization

This phase marks the transition from a local development environment to a **cloud-ready, production-grade infrastructure**. We will execute the Azure deployment strategy and implement modern DevOps patterns to ensure the graduation project is future-proof.

## User Review Required

> [!IMPORTANT]
> **Azure Budget Warning:** Deploying to Azure will consume part of your $100 budget. While we have implemented an auto-shutdown schedule (02:00 AM), ensure you manually stop the VM when not in use to maximize your credit.

> [!WARNING]
> **WSL Compatibility:** Kustomize and Kubernetes manifests are designed for AKS/EKS. Running them locally via Minikube/Kind will require an additional 4GB+ of RAM beyond our current 13GB ceiling.

## Proposed Changes

### 1. Azure Infrastructure Deployment
We will transition from "Plan-Only" to active provisioning of the Azure VM.
* **Terraform Execution:** Run `terraform apply` in `terraform/azure/` to provision the `Standard_B4ms` VM.
* **Auto-Bootstrap:** Verify that `cloud-init.sh` correctly installs Podman, pulls the repository, and starts the full V2 stack.

### 2. Kubernetes Readiness (Kustomize) [NEW]
To prove the architecture is cloud-native, we will create Kubernetes manifests.
* **Base Layer:** Standard Deployment and Service manifests for Kafka, Postgres, and Trino.
* **Kustomize Overlays:** Create a `local` overlay for Docker Desktop/Podman and an `azure` overlay for AKS (Managed Identities, Azure Disk CSI).

### 3. Modern Orchestration (Kestra)
We will finalize the transition from Airflow to Kestra for event-driven workflows.
* **Flow Definition:** Create a Kestra flow (`lakehouse_sync.yml`) that triggers on a new file in MinIO (S3 Trigger) and automatically refreshes the Trino Iceberg metadata.
* **UI Customization:** Configure the Kestra dashboard to show the lineage of the Federated Lakehouse.

### 4. Advanced Observability Tuning
* **Trino Monitoring:** Add the Trino JMX exporter to Prometheus to track query performance and federation latency.
* **Grafana V2 Dashboard:** Create a dedicated "Lakehouse Federation" dashboard showing cross-database query stats.

## Verification Plan

### Automated Infrastructure Test
1. Run `terraform plan` and `terraform apply`.
2. Verify SSH connectivity to the Azure VM.
3. Check the auto-shutdown cron job: `crontab -l`.

### Orchestration Test
1. Trigger the Kestra `lakehouse_sync` flow.
2. Verify that the Trino Iceberg table reflects new data within 30 seconds of the file landing in MinIO.
