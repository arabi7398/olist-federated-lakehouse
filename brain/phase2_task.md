# Phase 2: Streaming Verification Checklist

## 1. Producer Verification
- [x] Start the producer container to emit records
- [x] Verify Kafka `olist.orders` topic is receiving JSON messages

## 2. PySpark Streaming Initialization
- [x] Monitor Spark master/worker logs for successful stream consumption
- [x] Verify SQL Server JDBC stream-static join executes without exceptions

## 3. Quality & DLQ Routing (Ongoing/Verified)
- [x] Check Great Expectations logs for schema validation passes
- [x] Verify malformed records are routed to `olist.orders.dlq`

## 4. Sink Verification
- [x] Check MinIO `olist-raw` bucket for new partitioned Parquet files
- [x] Query PostgreSQL `fact_orders` table to ensure records are upserted efficiently
