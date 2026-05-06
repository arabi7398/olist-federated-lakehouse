# Walkthrough — Phase 3: dbt Transformations Execution

## What Was Accomplished
We successfully completed the third step of the Olist Data Pipeline, finalizing the Transformation Layer (Silver/Gold medallion pattern). By utilizing `dbt` (data build tool), we connected to our PostgreSQL data warehouse and converted the raw data ingested by PySpark streaming into clean, analytic-ready staging views and an incremental fact aggregation.

### Key Milestones Achieved
- Resolved a critical network binding conflict (in accordance with Guardrail Rule 5).
- Installed and configured pure `dbt-postgres` in an isolated Python virtual environment.
- Transformed staging models from historical streaming sources.
- Built a daily sales reporting model incrementally.
- Executed 13 schema validations guaranteeing zero data quality faults.

---

## Technical Details & Troubleshooting

### 1. Root Cause Analysis: Fixing Authentication Failure
> [!NOTE]
> Guardrail Rule #5 applied: **"No Blind Retries"**. When `dbt debug` returned `FATAL: password authentication failed for user "olist_user"`, we halted execution to diagnose instead of repeatedly restarting the container.

**Diagnosis:**
When checking the host utilizing port `5432` using `Get-Process`, we found a native Windows PostgreSQL server (PID 6308) secretly running in the background. Because `dbt` connected via localhost, the native service intercepted the credentials over IPv4 loopback (`127.0.0.1`), leading to authentication failure since it was unaware of Docker's `olist_user`.

**Resolution:**
Instead of mutating the native host state, we securely re-mapped the Docker container port for `olist-postgres`:
1. Updated `docker-compose.yml` to map `- "5433:5432"`.
2. Re-configured `.env` with `PG_PORT=5433`.
3. Overrode the hardcoded `dbt_project/profiles.yml` port logic to utilize the `.env` variable dynamically: `port: "{{ env_var('PG_PORT', '5432') | as_number }}"`.
4. Recreated the container with `podman compose up -d --force-recreate postgres` resulting in an instant `[OK connection ok]` via `dbt debug`.

### 2. Environment Setup
A local python scope was created to host `dbt-core` and the `dbt-postgres` adapter without polluting the primary user space.
```powershell
python -m venv .venv
.\.venv\Scripts\activate
pip install dbt-core==1.7.9 dbt-postgres==1.7.9
```

---

## Executed Data Models (`dbt run`)

We executed `dbt run --profiles-dir warehouse\dbt_project` to structure and aggregate the pipeline:

### Staging Layer (Silver)
| Model | Type | Strategy | Source | Description |
|-------|------|----------|--------|-------------|
| `stg_orders` | View | Re-create | `fact_orders` | Selects exclusively valid records (`order_id IS NOT NULL`), standardizes strings to lowercase, and accurately casts pricing fields to `NUMERIC(10,2)`. |
| `stg_customers` | View | Re-create | `dim_customers` | Applies `ROW_NUMBER() OVER(PARTITION BY customer_id ORDER BY valid_from DESC)` to cleanly resolve and deduplicate any overlapping SCD Type 2 dimensions into a clean flattened customer table. |

### Analytics Mart (Gold)
| Model | Type | Strategy | Source | Description |
|-------|------|----------|--------|-------------|
| `fct_daily_sales` | Table | Incremental | `stg_orders` + `stg_customers` | Highly optimized reporting table aggregating metric KPIs (total_revenue, order_count, GMV, total_freight, avg_order_value) over `date_key` mapping. Incrementally appends to previous runs to optimize CPU/Memory load on the PostgreSQL cluster. |

---

## Data Quality Validation (`dbt test`)

To fulfill our Medallion framework's reliability promise, we ran `dbt test` executing 13 distinct assertions on the final metrics:
- **`not_null`**: Verified all foreign keys and base calculations lack `NULL` values.
- **`accepted_values`**: Verified `order_status` solely consists of acceptable operational tags (`delivered`, `shipped`, `canceled`, etc.).
- **`unique`**: Enforced robust primary key uniqueness using composite key structures ensuring data fidelity (`date_key || '-' || customer_state`).

**Testing Result: Zero failures**
```
06:26:42  Done. PASS=13 WARN=0 ERROR=0 SKIP=0 TOTAL=13
```

## Moving Forward
With the Transformation Layer verified over production-analogous data, we are perfectly primed to advance to **Phase 4: Monitoring**, where we will extract those operational metrics using Prometheus, subsequently visualizing execution flows on Grafana dashboards.
