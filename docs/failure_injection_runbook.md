# Failure Injection Runbook

## Purpose
This runbook documents how to test pipeline resilience by simulating real-world failures. Use during demos to showcase fault tolerance.

---

## Scenario 1: Kafka Broker Failure

**Goal**: Verify Spark pauses and recovers without data loss.

```bash
# 1. Note the current fact_orders count
docker compose exec postgres psql -U olist_user -d olist -c "SELECT COUNT(*) FROM fact_orders;"

# 2. Stop Kafka
docker compose stop kafka

# 3. Observe Spark UI — streaming query will show "waiting for data"
# Wait 10-15 seconds

# 4. Restart Kafka
docker compose start kafka

# 5. Verify — count should resume growing, no gap in data
docker compose exec postgres psql -U olist_user -d olist -c "SELECT COUNT(*) FROM fact_orders;"
```

**Expected**: Spark pauses, retries connection, resumes from last offset. No duplicate or missing records.

---

## Scenario 2: Malformed Records → DLQ

**Goal**: Verify bad records are routed to Dead Letter Queue.

```bash
# 1. Inject 5 bad records
docker compose run --rm producer python /app/producer.py --inject-bad-records 5

# 2. Check DLQ topic for the bad records
docker compose exec kafka kafka-console-consumer \
    --bootstrap-server localhost:9092 \
    --topic olist.orders.dlq \
    --from-beginning --max-messages 5

# 3. Verify bad records are NOT in fact_orders
docker compose exec postgres psql -U olist_user -d olist -c "
    SELECT * FROM fact_orders WHERE order_id IS NULL LIMIT 5;
"
```

**Expected**: Bad records appear in DLQ topic, not in fact_orders table.

---

## Scenario 3: Spark Crash & Recovery

**Goal**: Verify checkpoint-based recovery produces no duplicates.

```bash
# 1. Note current count
docker compose exec postgres psql -U olist_user -d olist -c "SELECT COUNT(*) FROM fact_orders;"

# 2. Crash Spark (hard restart)
docker compose restart spark

# 3. Wait for Spark to reconnect (~30 seconds)

# 4. Verify — no duplicate order_ids
docker compose exec postgres psql -U olist_user -d olist -c "
    SELECT order_id, COUNT(*) as cnt
    FROM fact_orders
    GROUP BY order_id
    HAVING COUNT(*) > 1
    LIMIT 10;
"
```

**Expected**: Query returns 0 rows (no duplicates). Stream resumes from checkpoint.

---

## Scenario 4: Late Data Arrival

**Goal**: Verify watermark drops records beyond threshold.

```bash
# 1. Send records with timestamps 15 minutes in the past
docker compose run --rm producer python /app/producer.py --late-data-minutes 15

# 2. Check Spark UI — "numRowsDroppedByWatermark" should be > 0
# Open http://localhost:4040 → Streaming → Details
```

**Expected**: Records > 10 minutes late are dropped by watermark. Records ≤ 10 minutes late are processed normally.

---

## Scenario 5: Full Stack Restart

**Goal**: Verify named volumes preserve all state.

```bash
# 1. Note counts
docker compose exec postgres psql -U olist_user -d olist -c "SELECT COUNT(*) FROM fact_orders;"

# 2. Full stop and restart
docker compose down
docker compose up -d

# 3. Wait for health checks (~60 seconds)
make status

# 4. Verify all data is preserved
docker compose exec postgres psql -U olist_user -d olist -c "SELECT COUNT(*) FROM fact_orders;"
```

**Expected**: Counts match. Kafka offsets, Spark checkpoints, and PostgreSQL data all preserved via named volumes. Pipeline resumes automatically.
