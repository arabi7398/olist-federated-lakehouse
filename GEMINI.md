# Agent Directives

## Architecture
- Medallion architecture (Bronze/Silver/Gold)
- Sources: SQL Server (customers, sellers), MongoDB (reviews, products)
- Ingestion: Kafka (KRaft, no Zookeeper) -> PySpark Structured Streaming
- Storage: MinIO (S3 mock, raw Parquet) + PostgreSQL (star schema, Redshift mock)
- Transformation: dbt (PostgreSQL locally, Redshift on AWS)
- Orchestration: Airflow
- Monitoring: Great Expectations (quality), Prometheus + Grafana (observability)
- Infrastructure: Terraform

## Guardrails
1. **Cost Control** - Dry-run any BigQuery/Redshift query before execution.
2. **Read-Only by Default** - Explore schemas freely; DDL/DML requires explicit approval.
3. **Infrastructure as Code** - All cloud resources must be defined in Terraform.
4. **Kafka Topics** - Every topic must have a corresponding dead-letter queue (DLQ) topic with `.dlq` suffix and 7-day retention.
5. **Terminal Safety** - Never run destructive commands (`kubectl apply`, `terraform apply`, `docker compose down -v`) without approval.
6. **Docker Images** - All Docker images must use explicit tags. Refer to `docker_versions.env` for approved images. Never use `latest` without explicit approval. If an image is not listed, ask before adding.
7. **Git Flow** - Always open GitHub Issues for tracking work, and push changes via Pull Requests instead of committing directly to the `main` branch.
8. **Startup Protocol** - At the start of the project or before beginning a new development phase, always verify the container stack startup and execute a full end-to-end demo of the pipeline to ensure a baseline working state.
9. **Azure Budget Control** - For Azure deployments, always include auto-shutdown schedules (e.g., cron jobs in `cloud-init.sh` or Azure DevTest Labs schedules) to protect the $100 budget.
10. **User Execution Preference** - NEVER execute operational, infrastructure, or state-changing terminal commands automatically via run_command. Always provide the command code blocks in your response and allow the user to execute them manually on their own terminal.

## Scripting Rules (PowerShell / Windows)
1. **ASCII-Only in Scripts** - NEVER use Unicode decorative characters (em-dashes, arrows, checkmarks, box-drawing, emojis) inside `.ps1` files. PowerShell on Windows mangles non-ASCII when saved/loaded across encodings. Use plain ASCII alternatives: `--` for dashes, `->` for arrows, `[OK]` for checkmarks, `=` for horizontal rules.
2. **String Interpolation Safety** - In PowerShell double-quoted strings, always use `$($var)` subexpression syntax instead of `${var}` when followed by non-whitespace characters (e.g., `"TIMEOUT($($Sec)s)"` not `"TIMEOUT(${Sec}s)"`). The `${var}` syntax can cause parser ambiguity with adjacent text.
3. **Regex in Arguments** - When using `-split` with a regex pattern, ensure the pattern is the first element in the pipeline expression. Wrap in parentheses if needed: `($line.Trim()) -split '\|\|\|', 2`.
4. **Encoding on Save** - When rewriting `.ps1` files, always verify encoding is UTF-8 without BOM, or pure ASCII. Never silently convert to UTF-16.
5. **Test Scripts After Edit** - After modifying any `.ps1` script, always run a syntax check before considering the edit complete.
6. **Reserved Variable Names** - NEVER use `$Args` as a declared parameter name in PowerShell functions. It is a reserved automatic variable containing undeclared arguments. Using it as a parameter leads to empty values. Use `$CommandArgs` instead.
7. **Nested Shell Quoting** - When invoking `sh -c` via `podman/docker exec`, avoid nesting double quotes. Use single quotes for the inner command string to prevent premature termination of the outer shell string.
8. **Timezone Awareness** - When filtering logs or runs (like Airflow `list-runs`), avoid injecting local timezone dates (`Get-Date`) if the target system operates in UTC.
9. **Python Encoding on Windows** - When reading/writing files in Python scripts on Windows (like `add_limits.py`), always specify `encoding='utf-8'` to avoid `UnicodeDecodeError` (default is CP1252).

## Artifact & State Hygiene
1. **Single Source of Truth** - `Current_state.md` is the authoritative project status document. When completing a phase, update `Current_state.md` FIRST, then sync `task.md`, `memory_bank/phase_progress.md`, and `brain/context_*.md` to match.
2. **No Stale Checklists** - Before starting work, always compare `task.md` and `Current_state.md`. If they disagree, trust `Current_state.md` and fix `task.md` before proceeding.
3. **Memory Bank Updates** - After completing any phase or significant milestone, update `memory_bank/phase_progress.md` and `memory_bank/conversation_history.md` with the new status, date, and conversation ID.
4. **Context Snapshots** - Create a new `brain/context_YYYYMMDD.md` snapshot whenever the project advances to a new phase or significant architectural change occurs.

## Troubleshooting Procedures
1. **Log Collection & Review**: Always store logs natively and read them extensively before proceeding with any fixes or actions.
2. **Root Cause Identification**: Always explicitly specify and highlight the root cause of the issue in documentation before suggesting changes.
3. **Script-based Diagnostic Tooling**: Add all necessary testing and validation commands into dedicated automated script files instead of running sporadic terminal commands.
4. **Log Separation**: Ensure debugging scripts direct their output properly: maintain a separate file for general script execution logs, and a dedicated distinct file exclusively for error logs.
5. **No Blind Retries**: Never re-execute a failed command until the root cause of the first failure has been explicitly identified and documented. Diagnose first, fix second, then retry.
6. **Podman Engine Check** - On Windows, `podman version` (no arguments) returns the help text plus `ERROR: missing command`, causing false negatives. Always check engine health with `podman machine list` or `podman ps` instead of `podman version`.
7. **Podman Hang/OOM Recovery** - If container creation hangs or multiple core containers inexplicably go into `Error` state under heavy load (20+ containers), it is likely a WSL VM crash. Recover by running `wsl --shutdown` and `podman machine start`.
8. **Sequential Startup Requirement** - For stacks with >10 containers, NEVER use `docker compose up -d` for the whole stack. Always use a layered startup script (e.g., `scripts/start_sequentially.ps1`) that waits for core database health before starting processing layers.
9. **Postgres Recovery Guard** - If the host crashes, PostgreSQL may enter a "Recovery Mode" loop. Downstream services (Airflow, Spark) will fail to connect. Restart the Postgres container and wait for an explicit "healthy" status before starting app layers.
10. **Spark Data Durability** - Always use `startingOffsets: earliest` in `stream_processor.py` to ensure historical messages are processed if the Spark checkpoint is lost or the system crashes during production.
11. **MinIO Health Checks** - Always use `http://localhost:9000/minio/health/live` for automated health pings. Avoid port 9001 (Console) as it is unreliable for non-authenticated pings.

## Key Files
| File | Purpose |
|------|---------|
| `docker-compose.yml` | Service definitions (13 core + profiles) |
| `docker_versions.env` | Pinned image tags |
| `.env` / `.env.example` | Runtime environment variables |
| `VERSIONS.md` | Human-readable version table |
| `Current_state.md` | Living project status (AUTHORITATIVE) |
| `task.md` | Testing checklist (sync with Current_state.md) |
| `diagnostics.ps1` | Full stack diagnostic script (ASCII-safe, timeout-safe) |
| `brain/context_*.md` | Timestamped context snapshots |
| `brain/phase2_task.md` | Phase 2 streaming verification checklist |
| `memory_bank/` | Project memory: conversation history, phase progress, walkthrough |
| `Plan_finish.md` | V1 completion plan (Phases 4-5, target May 7) |
| `Enhancement_implementation_plan.md` | V2 federated lakehouse plan (target May 8) |

## Resolved Issues Log
| Issue | Root Cause | Rule Added |
|-------|-----------|------------|
| `diagnostics.ps1` parse errors | Unicode em-dashes, arrows, checkmarks in `.ps1` | Scripting Rule #1 (ASCII-Only) |
| `${e}s` string interpolation failure | `${var}` ambiguous with adjacent chars in PS | Scripting Rule #2 (Subexpression Syntax) |
| `task.md` showing Phase 2 as blocked | State files not synced after phase completion | Artifact Rule #1-2 (Single Source of Truth) |
| `podman version` returning help + error | Podman CLI requires subcommand, "version" is treated as arg | Troubleshooting #6 (Podman Engine Check) |
| `memory_bank/phase_progress.md` stale | Phase 3 completed but progress not updated | Artifact Rule #3 (Memory Bank Updates) |
| `diagnostics.ps1` empty arguments | PowerShell `$Args` conflict with reserved variable | Scripting Rule #6 (Reserved Variable Names) |
| `verify_phase4_5.ps1` shell syntax errors | Nested double quotes in `sh -c` | Scripting Rule #7 (Nested Shell Quoting) |
| Podman machine unresponsive | WSL backend crash under heavy load | Troubleshooting #7 (Podman Hang Recovery) |
| Airflow DAG stuck queued | DAGs are paused by default in Airflow | Must unpause DAG before triggering |
| Airflow `list-runs` no data found | `-s` flag used local timezone against Airflow UTC logs | Scripting Rule #8 (Timezone Awareness) |
| Postgres "Recovery Mode" loops | Sudden OOM/Crash corrupted Postgres state | Troubleshooting Rule #48 (Recovery Guard) |
| Spark processed 0 messages | `latest` offsets skipped data during startup lag | Troubleshooting Rule #49 (Spark Durability) |
| Verification script timeouts | 20+ containers fighting for I/O simultaneously | Troubleshooting Rule #47 (Sequential Startup) |
