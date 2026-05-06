# Live Demo Script — Olist Data Engineering Pipeline

## Prerequisites
- Docker Desktop running with ≥8 GB RAM
- Olist dataset CSVs in `data/` directory
- `.env` file configured (from `.env.example`)

## Demo Walkthrough (15–20 minutes)

### 1. Start the Stack (2 min)
```bash
make up
make status
```
**Show**: Docker containers all healthy, named services visible.

### 2. Start the Producer (2 min)
```bash
make produce-loop
```
**Show**: Terminal output with messages flowing, `📤 Sent N messages` logs.

### 3. Verify Kafka Messages (1 min)
```bash
docker compose exec kafka kafka-console-consumer \
    --bootstrap-server localhost:9092 \
    --topic olist.orders \
    --from-beginning --max-messages 3
```
**Show**: Nested JSON messages with order header + items array.

### 4. Open Spark UI (2 min)
Open [http://localhost:4040](http://localhost:4040)
**Show**: Active streaming query, batches processing, input rate graph.

### 5. Check MinIO (1 min)
Open [http://localhost:9001](http://localhost:9001) (minioadmin/minioadmin)
**Show**: `olist-raw` bucket with Parquet files partitioned by `order_status`.

### 6. Query PostgreSQL (2 min)
```bash
docker compose exec postgres psql -U olist_user -d olist -c "
    SELECT order_status, COUNT(*), SUM(price)::NUMERIC(10,2) as revenue
    FROM fact_orders
    GROUP BY order_status
    ORDER BY revenue DESC;
"
```
**Show**: Rows growing in real-time as streaming pipeline writes data.

### 7. Power BI Dashboard (2 min)
Open Power BI connected to PostgreSQL.
**Show**: Revenue by state map, order funnel, delivery SLA metrics updating.

### 8. Failure Injection Demo (3 min)
```bash
# Stop Kafka — show Spark pauses
docker compose stop kafka

# Wait 10 seconds...
docker compose start kafka

# Show Spark resumes from checkpoint — no data loss
```
**Show**: Spark UI shows pause and recovery, row counts are consistent.

### 9. Monitoring Dashboard (1 min)
*(If monitoring profile is active)*
Open [http://localhost:3000](http://localhost:3000) (admin/admin)
**Show**: Grafana dashboard with order count, Kafka lag, batch duration.

### 10. dbt Tests (1 min)
```bash
make dbt-test
```
**Show**: All tests passing (not_null, unique, accepted_values).

### 11. Q&A

---

## Talking Points
- **Exactly-once semantics**: Checkpoint + idempotent upsert (ON CONFLICT)
- **Late data handling**: 10-minute watermark
- **Data quality**: Two-tier approach (Spark filters + Great Expectations)
- **Local-first**: MinIO + PostgreSQL → no AWS costs during development
- **Portability**: Evaluator can `make up` and see the full pipeline in minutes
