# Final Conversation Summary: PC Migration Checkpoint

**Date**: May 12, 2026
**Project**: Olist Federated Lakehouse (DPro)
**Status**: Verified Baseline Ready for Migration

## 🛠️ Infrastructure Stabilization
We resolved the critical WSL2/Podman instability issues that were causing PostgreSQL to enter "Recovery Mode" and crashing the downstream Airflow/Spark pipelines.
- **Sequential Startup**: Implemented `scripts/start_sequentially.ps1`. This script replaces the heavy `docker compose up -d` with a 5-layer staggered boot sequence. It explicitly waits for core databases (Kafka, Postgres, SQL Server) to become `Healthy` before starting processing engines.
- **Auto-Recovery**: Created `fix_pipeline_issues.ps1` to clear recovery loops and handle engine freezes.
- **Verification**: Updated `verify_all_services.ps1` with corrected MinIO health endpoints and robust status checks for all 26+ containers.

## 📊 Data Flow Optimization
We diagnosed why the `fact_orders` table and MinIO buckets remained empty despite a running producer.
- **Spark Offset Fix**: Updated `streaming/stream_processor.py` from `latest` to `earliest` offsets. This ensures that even if Spark boots after the producer, it will correctly pull the 150,000+ historical messages from Kafka into the DWH.
- **Memory Capping**: Enforced strict 2GB limits on Spark and 1GB on SQL Server to prevent host RAM exhaustion.

## 🧠 Phase 8: AI/ML Design Pivot
We finalized the design for the AI Inference layer (Phase 8) to work within your hardware limits:
- **Architecture**: Move away from Docker-based GPU passthrough (instable in WSL2).
- **Native Host Inference**: Run `llama-server.exe` natively on Windows using the **Vulkan** backend to fully utilize your **AMD Radeon R7 M340 (4GB VRAM)**.
- **Gateway Pattern**: The Dockerized `prediction-api` will act as a lightweight proxy, routing requests from the Graduation Portal to the native host server.

## 🚀 Migration Checkpoint
The repository is now in a "Verified Baseline" state.
- **State Files Updated**: `Current_state.md`, `task.md`, and `memory_bank/phase_progress.md` now reflect the finalized V1/V2 stability.
- **Next Machine Steps**: On the new PC, run `scripts/start_sequentially.ps1` followed by `verify_all_services.ps1` to resume.

---
*This artifact serves as the authoritative decision log for the migration from local dev to the high-spec host.*
