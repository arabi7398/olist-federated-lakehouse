# Conversation History & Migration Checkpoint

**Date**: May 12, 2026
**Objective**: Stabilize the Federated Lakehouse, troubleshoot WSL2 crashes, and prepare for repository migration to a higher-spec PC.

## Key Discussions & Decisions

### 1. The AMD GPU AI Architecture Pivot
We began by analyzing how to utilize your **AMD Radeon R7 M340 (4GB VRAM)** for the Phase 8 Machine Learning integrations. 
- **Initial Idea**: Attempting to pass the AMD GPU through WSL2 into the Docker containers using Microsoft's `torch-directml` backend.
- **The Pivot**: Recognizing the heavy performance penalty and instability of WSL2 AMD passthrough, we pivoted to a far superior architecture. We decided to run **`llama.cpp` natively on your Windows Host** utilizing the **Vulkan** backend. 
- **New Architecture**: Your Docker-based FastAPI `prediction-api` will act purely as a lightweight router. It will receive requests from the Graduation Portal and forward them to your host machine (`host.containers.internal`) where `llama-server.exe` runs a highly efficient `Qwen2.5-Coder-3B-Instruct-Q4_K_M.gguf` model using your 4GB VRAM.

### 2. WSL2 Instability & Auto-Recovery
While attempting to verify the Phase 6 Federated Lakehouse (Trino + ClickHouse), we encountered severe WSL2 stability issues due to extreme memory load (running 20+ heavy Java/Database containers simultaneously).
- **The Symptoms**: Container startups timed out. PostgreSQL crashed and entered "Recovery Mode". Because Postgres was recovering, Airflow crashed, and Spark failed to write to `fact_orders` or MinIO.
- **The Fixes**: Created two critical scripts:
  - `verify_all_services.ps1`: A robust script to check the health of all core containers, Trino federation, and data pipelines.
  - `fix_pipeline_issues.ps1`: An automated recovery script that safely restarts Postgres, clears the recovery loop, and restarts dependent services (Airflow & Spark).

### 3. Flink, PeerDB, and Kestra (Deferred)
We discussed integrating the newly deployed Flink, PeerDB, and Kestra containers into active roles (Flink for Iceberg streaming, PeerDB for Postgres-to-ClickHouse syncing, Kestra for event-driven maintenance). However, we deliberately chose to **revert back to the stable V1 stack** (Spark + Airflow) to ensure bulletproof reliability for the upcoming graduation demo.

### 4. The PC Migration Checkpoint
Realizing the physical limitations of the current hardware, we officially paused local deployment. All repository memory banks (`Current_state.md`, `task.md`, `memory_bank/phase_progress.md`) were updated to reflect a **PC Migration Checkpoint**. 

## Next Steps on the New PC
When you clone this repository onto your new hardware, your immediate checklist is:
1. Ensure the new Podman/Docker engine has at least **16GB of RAM** allocated.
2. Run `docker compose --profile orchestration up -d` to spin up the core architecture.
3. Run `verify_all_services.ps1` to ensure a green baseline.
4. Implement the Native Windows `llama.cpp` inference setup for Phase 8.
5. Deploy the Kubernetes manifests to Azure AKS via ArgoCD for Phase 7.
