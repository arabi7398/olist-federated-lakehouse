# Setup Guide

## Prerequisites

| Requirement | Minimum | Recommended |
|-------------|---------|-------------|
| **Docker Desktop** | 4.20+ | Latest |
| **Docker Memory** | ≥8 GB (core services) | ≥12 GB (full stack) |
| **Disk Space** | 10 GB | 20 GB |
| **Git** | 2.30+ | Latest |
| **Python** (optional, for local tests) | 3.11+ | 3.11 |

> **⚠️ Docker Memory**: The full stack (monitoring + orchestration) requires ≥12 GB RAM. Update via Docker Desktop → Settings → Resources → Memory.

---

## Step 1: Clone the Repository

```bash
git clone <repo-url> DPro
cd DPro
```

## Step 2: Download the Olist Dataset

**Option A — Kaggle API** (recommended):
```bash
pip install kaggle
kaggle datasets download -d olistbr/brazilian-ecommerce -p data/ --unzip
```

**Option B — Manual Download**:
1. Visit [kaggle.com/datasets/olistbr/brazilian-ecommerce](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce)
2. Download and unzip all CSV files into the `data/` directory

### Required Files
Verify that `data/` contains:
```
data/
├── olist_customers_dataset.csv
├── olist_sellers_dataset.csv
├── olist_products_dataset.csv
├── olist_order_items_dataset.csv
├── olist_order_reviews_dataset.csv
└── olist_orders_dataset.csv
```

## Step 3: Configure Environment

```bash
cp .env.example .env
```

The default values work out of the box for local development. Edit `.env` only if you need to customize passwords or add AWS credentials (Stretch tier).

## Step 4: Start the Stack

**Core services only** (Kafka, SQL Server, MongoDB, MinIO, PostgreSQL, Spark):
```bash
make up
```
*(Note: The `minio-init` service will automatically create the required `olist-raw` and `olist-checkpoints` buckets using the MinIO client `mc`.)*

**Full stack** (adds Prometheus, Grafana, Airflow):
```bash
make up-full
```

Wait ~60 seconds for all services to become healthy, then verify:
```bash
make status
```

## Step 5: Verify Services

| Service | URL | Credentials |
|---------|-----|-------------|
| MinIO Console | http://localhost:9001 | minioadmin / minioadmin |
| Mongo Express | http://localhost:8082 | — |
| Spark UI | http://localhost:4040 | — (active when streaming) |
| Schema Registry | http://localhost:8081 | — |
| Grafana | http://localhost:3000 | admin / admin |
| Airflow | http://localhost:8080 | — |

## Step 6: Run the Producer

```bash
# Single pass at 10 msg/s
make produce

# Infinite loop with timestamp shifting
make produce-loop

# With bad record injection
make produce-bad
```

## Step 7: Verify Data Flow

1. Check Kafka messages:
   ```bash
   docker compose exec kafka kafka-console-consumer --bootstrap-server localhost:9092 --topic olist.orders --from-beginning --max-messages 5
   ```

2. Check MinIO for Parquet files: http://localhost:9001 → bucket `olist-raw`

3. Check PostgreSQL:
   ```bash
   docker compose exec postgres psql -U olist_user -d olist -c "SELECT COUNT(*) FROM fact_orders;"
   ```

---

## Troubleshooting

| Issue | Solution |
|-------|----------|
| Containers won't start | Increase Docker memory to ≥8 GB |
| Kafka connection refused | Wait 30s after startup; check `make logs-kafka` |
| SQL Server init fails | Ensure `.csv` files exist in `data/` directory |
| Spark UI not loading | Spark UI only appears when a streaming job is active |
| MinIO buckets missing | Run `docker compose restart minio-init` |

## Teardown

```bash
# Stop all containers (preserve data volumes)
make down

# Stop AND delete all data
make clean
```
