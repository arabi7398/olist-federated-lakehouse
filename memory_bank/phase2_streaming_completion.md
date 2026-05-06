# Walkthrough — Phase 2: Streaming Verification Execution

## What Was Accomplished
Phase 2 served as the critical validation stage for the architectural core of the Olist Data Pipeline: the **Ingestion and Bronze Storage layers**. We successfully simulated a live, infinite stream of e-commerce data originating from Kafka, processed it via PySpark Structured Streaming, validated it with Great Expectations, and continuously synced it reliably down to multiple destinations safely.

### Key Milestones Achieved
- End-to-end event generation streaming nested JSON messages.
- Zero-loss micro-batch consumption in PySpark.
- Demonstrated robust Stream-Static joining by combining fast-moving Kafka orders with relational data held securely in an active SQL Server database.
- Perfected multi-sink routing (`foreachBatch`) concurrently writing output safely to MinIO (S3 mock) and PostgreSQL (Redshift mock).
- Established automatic Dead Letter Queue (DLQ) routing for structurally malformed/failed records. 

---

## Technical Details & Architecture

### 1. Simulated Event Generation (`producer.py`)
Developed a highly resilient, loop-capable Python-to-Kafka application utilizing `kafka-python`.
- **Payload Structure**: Simulates realistic structural complexity by transmitting nested JSON payloads, encapsulating individual items inside their parent order events.
- **Fail Testing**: To explicitly trigger the DLQ, injected bad records (ex: `order_id` is null, structurally incorrect datatypes) directly into the stream utilizing the `--inject-bad-records` flag.
- **Continuous Execution**: Shifted event timestamps relative to real-time during `--loop` mode allowing for infinite test payloads.

### 2. PySpark Stream Processor (`stream_processor.py`)
The `apache/spark:3.4.1` container acted as the heavyweight data engine executing a 9-stage Directed Acyclic Graph (DAG) for processing:
1. **Consumption:** Read from `olist.orders` topic utilizing KRaft mode without ZooKeeper dependency.
2. **Parsing:** Exploded nested arrays (`items`) and cast string timestamps into physical `TimestampType` using an explicit `StructType` schema. 
3. **Cross-Engine Join:** Preloaded `customers` securely from SQL Server via a JDBC connection and executed a broad, left stream-static join using `customer_id` natively integrating `customer_state` onto live purchase events.
4. **Watermarking**: Imposed a 10-minute watermark threshold on `order_purchase_timestamp` guaranteeing late-arrival resilience.

### 3. The Two-Tier Data Quality Strategy
Implemented a highly-optimized dual-layer defense system against bad data:
- **Tier 1 (Instantaneous):** PySpark dataframe `.filter()` constraints running on *every* record during *every* micro-batch removing structural defects instantaneously (e.g., purely NULL identifiers or injected flags).
- **Tier 2 (Analytical):** Great Expectations framework. Executed solely on every 10th batch. Evaluated deeper business logic such as price boundary limits (0–100k) and explicitly accepted operational `order_status` values, allowing pipeline velocity without crippling the CPU cycle on expensive validations.

### 4. Multi-Destination Write (`foreachBatch`)
Utilized PySpark's custom micro-batch functional mapping to flush fully prepared clean records to two disparate technologies simultaneously:
1. **MinIO (Raw Data Lake Layer)**: 
   - Flushed directly into Parquet block format. 
   - Partitioned structurally across the network utilizing `.partitionBy("order_status")` at path `s3a://olist-raw/orders/`.
2. **PostgreSQL (Structured Data Warehouse Layer)**:
   - Written efficiently via robust UPSERT logic ensuring true idempotency.
   - Leveraged `INSERT ... ON CONFLICT (order_id, order_item_id) DO UPDATE SET ...` via temporary staging tables.

### 5. DLQ Redirection
Constructed explicit logic mapping records failing Tier 1 directly back up into the secondary Kafka topic -> `olist.orders.dlq`. Fulfilling Guardrail Rule #4 regarding retention requirements and debugging capabilities.

---

## Verification & Tooling

To objectively measure pipeline success devoid of unproven claims, our comprehensive command-line diagnostic tool (`diagnostics.ps1` - 351 lines) queried every node simultaneously, confirming:
- Kafka topics explicitly acknowledged the micro-batch delivery numbers.
- `olist-minio` confirmed parquet files safely existing across multiple partition subfolders. 
- `verify_postgres.ps1` confirmed `fact_orders` successfully ingested counts seamlessly matching input.

## Moving Forward
With the raw streaming inputs correctly ingested and processed in the Bronze layer, this success unlocked our ability to proceed directly into the analytical processing stage documented efficiently in the **Phase 3 dbt completion log**.
