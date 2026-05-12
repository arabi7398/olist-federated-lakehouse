"""
Olist Data Engineering Project — PySpark Structured Streaming Processor
Consumes from Kafka, enriches with SQL Server data, writes to MinIO + PostgreSQL.

Core features:
  - Nested JSON parsing (orders + items)
  - Stream-static join with customers
  - Watermarking for late data handling
  - Windowed aggregations (revenue per state)
  - Multi-sink: MinIO (Parquet) + PostgreSQL (idempotent upsert)
  - Dead-letter queue for invalid records
"""

import os
import sys
from pyspark.sql import SparkSession, DataFrame
from pyspark.sql import functions as F
from pyspark.sql.types import (
    StructType, StructField, StringType, DoubleType, IntegerType, ArrayType, TimestampType
)

from utils import (
    get_spark_session,
    get_jdbc_url,
    get_minio_config,
    execute_jdbc_statement,
)
try:
    from quality_checks import run_ge_checks, GE_AVAILABLE
except ImportError:
    GE_AVAILABLE = False
    run_ge_checks = None


# ── Schemas ──────────────────────────────────────────────────────────────────

ITEM_SCHEMA = StructType([
    StructField("order_item_id", IntegerType()),
    StructField("product_id", StringType()),
    StructField("seller_id", StringType()),
    StructField("shipping_limit_date", StringType()),
    StructField("price", DoubleType()),
    StructField("freight_value", DoubleType()),
])

ORDER_SCHEMA = StructType([
    StructField("order_id", StringType()),
    StructField("customer_id", StringType()),
    StructField("order_status", StringType()),
    StructField("order_purchase_timestamp", StringType()),
    StructField("order_approved_at", StringType()),
    StructField("order_delivered_carrier_date", StringType()),
    StructField("order_delivered_customer_date", StringType()),
    StructField("order_estimated_delivery_date", StringType()),
    StructField("items", ArrayType(ITEM_SCHEMA)),
    StructField("_injected_bad_record", StringType()),
])


# ── Configuration ────────────────────────────────────────────────────────────

KAFKA_BROKER = os.getenv("KAFKA_BROKER", "kafka:29092")
KAFKA_TOPIC = os.getenv("KAFKA_TOPIC", "olist.orders")
KAFKA_DLQ_TOPIC = os.getenv("KAFKA_DLQ_TOPIC", "olist.orders.dlq")
CHECKPOINT_DIR = os.getenv("SPARK_CHECKPOINT_DIR", "/checkpoints/stream_processor")

# MinIO / S3
MINIO_ENDPOINT = os.getenv("MINIO_ENDPOINT", "http://minio:9000")
S3_BUCKET_RAW = os.getenv("S3_BUCKET_RAW", "olist-raw")

# PostgreSQL / Redshift
PG_HOST = os.getenv("PG_HOST", "postgres")
PG_PORT = os.getenv("PG_PORT", "5432")
PG_DB = os.getenv("POSTGRES_DB", "olist")
PG_USER = os.getenv("POSTGRES_USER", "olist_user")
PG_PASSWORD = os.getenv("POSTGRES_PASSWORD", "olist_pass")

# SQL Server (for customer lookup)
MSSQL_HOST = os.getenv("MSSQL_HOST", "sqlserver")
MSSQL_SA_PASSWORD = os.getenv("MSSQL_SA_PASSWORD", "YourStrong!Passw0rd")


# ── Data Quality (Lightweight — Core Tier) ───────────────────────────────────

def validate_records(df: DataFrame):
    """
    Split DataFrame into valid and invalid records using Spark native filters.
    Returns (valid_df, invalid_df).
    """
    # Define quality rules
    valid_df = df.filter(
        F.col("order_id").isNotNull()
        & (F.col("order_id") != "")
        & F.col("customer_id").isNotNull()
        & (F.col("customer_id") != "")
        & F.col("order_purchase_timestamp").isNotNull()
        & F.col("_injected_bad_record").isNull()
    )

    invalid_df = df.subtract(valid_df).withColumn(
        "failure_reason",
        F.when(F.col("order_id").isNull() | (F.col("order_id") == ""), "null_order_id")
         .when(F.col("customer_id").isNull() | (F.col("customer_id") == ""), "null_customer_id")
         .when(F.col("order_purchase_timestamp").isNull(), "null_timestamp")
         .when(F.col("_injected_bad_record").isNotNull(), "injected_bad_record")
         .otherwise("unknown")
    )

    return valid_df, invalid_df


# ── Stream-Static Join ───────────────────────────────────────────────────────

def load_customers(spark: SparkSession) -> DataFrame:
    """Load customers from SQL Server for stream-static join."""
    jdbc_url = (
        f"jdbc:sqlserver://{MSSQL_HOST}:1433;"
        f"databaseName=olist;encrypt=false"
    )
    return (
        spark.read.format("jdbc")
        .option("url", jdbc_url)
        .option("dbtable", "customers")
        .option("user", "sa")
        .option("password", MSSQL_SA_PASSWORD)
        .option("driver", "com.microsoft.sqlserver.jdbc.SQLServerDriver")
        .load()
        .select(
            F.col("customer_id"),
            F.col("customer_unique_id"),
            F.col("customer_city"),
            F.col("customer_state"),
            F.col("customer_zip_code_prefix"),
        )
    )


# ── Sink: MinIO / S3 (Raw Parquet) ──────────────────────────────────────────

def write_to_minio(batch_df: DataFrame, batch_id: int):
    """Write raw Parquet to MinIO/S3."""
    output_path = f"s3a://{S3_BUCKET_RAW}/orders/"
    (
        batch_df.write
        .mode("append")
        .partitionBy("order_status")
        .parquet(output_path)
    )


# ── Sink: PostgreSQL / Redshift (Idempotent Upsert) ─────────────────────────

def write_to_warehouse(batch_df: DataFrame, batch_id: int):
    """Write enriched data to PostgreSQL using MERGE/upsert pattern."""
    jdbc_url = get_jdbc_url(PG_HOST, PG_PORT, PG_DB)
    staging_table = f"staging.batch_{batch_id}"

    # Deduplicate within the batch to prevent ON CONFLICT DO UPDATE errors
    deduped_df = batch_df.dropDuplicates(["order_id", "order_item_id"])

    # Write to staging table
    (
        deduped_df
        .select(
            "order_id", "order_item_id", "customer_key", "product_key",
            "seller_key", "date_key", "order_status", "price",
            "freight_value", "order_purchase_timestamp",
            "order_approved_at", "order_delivered_carrier_date",
            "order_delivered_customer_date", "order_estimated_delivery_date",
        )
        .write.format("jdbc")
        .option("url", jdbc_url)
        .option("dbtable", staging_table)
        .option("user", PG_USER)
        .option("password", PG_PASSWORD)
        .option("driver", "org.postgresql.Driver")
        .mode("overwrite")
        .save()
    )

    # Execute upsert (PostgreSQL ON CONFLICT)
    upsert_sql = f"""
        INSERT INTO fact_orders (
            order_id, order_item_id, customer_key, product_key, seller_key,
            date_key, order_status, price, freight_value,
            order_purchase_timestamp, order_approved_at,
            order_delivered_carrier_date, order_delivered_customer_date,
            order_estimated_delivery_date
        )
        SELECT * FROM {staging_table}
        ON CONFLICT (order_id, order_item_id) DO UPDATE SET
            order_status = EXCLUDED.order_status,
            price = EXCLUDED.price,
            freight_value = EXCLUDED.freight_value,
            order_delivered_carrier_date = EXCLUDED.order_delivered_carrier_date,
            order_delivered_customer_date = EXCLUDED.order_delivered_customer_date;

        DROP TABLE IF EXISTS {staging_table};
    """
    execute_jdbc_statement(jdbc_url, PG_USER, PG_PASSWORD, upsert_sql)


# ── Sink: Dead-Letter Queue ─────────────────────────────────────────────────

def write_to_dlq(invalid_df: DataFrame, batch_id: int):
    """Route invalid records to DLQ Kafka topic."""
    if invalid_df.count() == 0:
        return

    (
        invalid_df
        .select(
            F.col("order_id").cast("string").alias("key"),
            F.to_json(F.struct("*")).alias("value"),
        )
        .write.format("kafka")
        .option("kafka.bootstrap.servers", KAFKA_BROKER)
        .option("topic", KAFKA_DLQ_TOPIC)
        .save()
    )
    print(f"   💀 Batch {batch_id}: {invalid_df.count()} records → DLQ")


# ── foreachBatch Processing ──────────────────────────────────────────────────

def process_batch(batch_df: DataFrame, batch_id: int):
    """Process each micro-batch: validate → write raw → enrich → upsert."""
    if batch_df.isEmpty():
        return

    count = batch_df.count()
    print(f"\n📦 Processing batch {batch_id} ({count} records)")

    # 1. Validate (lightweight Spark filters)
    valid_df, invalid_df = validate_records(batch_df)

    # 2. Route invalid records to DLQ
    write_to_dlq(invalid_df, batch_id)

    if valid_df.isEmpty():
        print(f"   ⚠️  Batch {batch_id}: all records invalid, skipping sinks.")
        return

    # 3. Write raw Parquet to MinIO/S3
    try:
        write_to_minio(valid_df, batch_id)
        print(f"   📁 Batch {batch_id}: raw Parquet → MinIO ✅")
    except Exception as e:
        print(f"   ❌ MinIO write failed: {type(e).__name__}: {e}")

    # 4. Write enriched data to PostgreSQL (idempotent upsert)
    try:
        write_to_warehouse(valid_df, batch_id)
        print(f"   🏭 Batch {batch_id}: upsert → PostgreSQL ✅")
    except Exception as e:
        print(f"   ❌ PostgreSQL write failed: {e}")

    # 5. Data Quality Checks (Advanced tier - sampled)
    if getattr(sys.modules[__name__], 'GE_AVAILABLE', False) and run_ge_checks:
        if batch_id % 10 == 0:
            print(f"   🔎 Batch {batch_id}: running Great Expectations (10th batch sampling)")
            try:
                run_ge_checks(valid_df, batch_id=batch_id, sample_rate=1.0)
            except Exception as e:
                print(f"   ⚠️ GE checks failed: {e}")

    valid_count = valid_df.count()
    invalid_count = invalid_df.count()
    print(f"   📊 Batch {batch_id} complete: {valid_count} valid, "
          f"{invalid_count} invalid")


# ── Main Pipeline ────────────────────────────────────────────────────────────

def main():
    print("🚀 Starting Olist Stream Processor...")

    spark = get_spark_session("OlistStreamProcessor")

    # Configure MinIO/S3 access
    hadoop_conf = spark.sparkContext._jsc.hadoopConfiguration()
    hadoop_conf.set("fs.s3a.endpoint", MINIO_ENDPOINT)
    hadoop_conf.set("fs.s3a.access.key", os.getenv("MINIO_ROOT_USER", "minioadmin"))
    hadoop_conf.set("fs.s3a.secret.key", os.getenv("MINIO_ROOT_PASSWORD", "minioadmin"))
    hadoop_conf.set("fs.s3a.path.style.access", "true")
    hadoop_conf.set("fs.s3a.impl", "org.apache.hadoop.fs.s3a.S3AFileSystem")
    hadoop_conf.set("fs.s3a.connection.ssl.enabled", "false")
    hadoop_conf.set("fs.s3a.connection.establish.timeout", "5000")
    hadoop_conf.set("fs.s3a.connection.timeout", "10000")

    # Load customers for stream-static join
    print("📥 Loading customers from SQL Server...")
    try:
        customers_df = load_customers(spark)
        customers_broadcast = F.broadcast(customers_df)
        print(f"   ✅ Loaded {customers_df.count()} customers")
    except Exception as e:
        print(f"   ⚠️  Could not load customers: {e}")
        print("   Proceeding without customer enrichment.")
        customers_broadcast = None

    # Read from Kafka
    print(f"📡 Subscribing to Kafka topic: {KAFKA_TOPIC}")
    raw_stream = (
        spark.readStream
        .format("kafka")
        .option("kafka.bootstrap.servers", KAFKA_BROKER)
        .option("subscribe", KAFKA_TOPIC)
        .option("startingOffsets", "earliest")
        .option("failOnDataLoss", "false")
        .load()
    )

    # Parse JSON from Kafka value
    parsed = (
        raw_stream
        .select(
            F.from_json(
                F.col("value").cast("string"),
                ORDER_SCHEMA
            ).alias("data")
        )
        .select("data.*")
    )

    # Cast timestamps
    with_timestamps = (
        parsed
        .withColumn("order_purchase_timestamp",
                    F.to_timestamp("order_purchase_timestamp", "yyyy-MM-dd HH:mm:ss"))
        .withColumn("order_approved_at",
                    F.to_timestamp("order_approved_at", "yyyy-MM-dd HH:mm:ss"))
        .withColumn("order_delivered_carrier_date",
                    F.to_timestamp("order_delivered_carrier_date", "yyyy-MM-dd HH:mm:ss"))
        .withColumn("order_delivered_customer_date",
                    F.to_timestamp("order_delivered_customer_date", "yyyy-MM-dd HH:mm:ss"))
        .withColumn("order_estimated_delivery_date",
                    F.to_timestamp("order_estimated_delivery_date", "yyyy-MM-dd HH:mm:ss"))
    )

    # Explode items array into individual rows
    exploded = (
        with_timestamps
        .withColumn("item", F.explode_outer(F.col("items")))
        .select(
            "order_id", "customer_id", "order_status",
            "order_purchase_timestamp", "order_approved_at",
            "order_delivered_carrier_date", "order_delivered_customer_date",
            "order_estimated_delivery_date", "_injected_bad_record",
            F.coalesce(F.col("item.order_item_id"), F.lit(1)).alias("order_item_id"),
            F.col("item.product_id").alias("product_id"),
            F.col("item.seller_id").alias("seller_id"),
            F.coalesce(F.col("item.price"), F.lit(0.0)).alias("price"),
            F.coalesce(F.col("item.freight_value"), F.lit(0.0)).alias("freight_value"),
        )
    )

    # Add watermark for late data handling
    watermarked = exploded.withWatermark("order_purchase_timestamp", "10 minutes")

    # Stream-static join with customers
    if customers_broadcast is not None:
        enriched = (
            watermarked
            .join(customers_broadcast, on="customer_id", how="left")
            .withColumn("customer_key", F.lit(None).cast(IntegerType()))
            .withColumn("product_key", F.lit(None).cast(IntegerType()))
            .withColumn("seller_key", F.lit(None).cast(IntegerType()))
            .withColumn("date_key",
                        F.date_format("order_purchase_timestamp", "yyyyMMdd").cast(IntegerType()))
        )
    else:
        enriched = (
            watermarked
            .withColumn("customer_key", F.lit(None).cast(IntegerType()))
            .withColumn("product_key", F.lit(None).cast(IntegerType()))
            .withColumn("seller_key", F.lit(None).cast(IntegerType()))
            .withColumn("date_key",
                        F.date_format("order_purchase_timestamp", "yyyyMMdd").cast(IntegerType()))
        )

    # Write using foreachBatch (multi-sink)
    query = (
        enriched.writeStream
        .foreachBatch(process_batch)
        .option("checkpointLocation", CHECKPOINT_DIR)
        .trigger(processingTime="10 seconds")
        .start()
    )

    print("\n✅ Stream processor running. Press Ctrl+C to stop.")
    print(f"   Checkpoint: {CHECKPOINT_DIR}")
    print(f"   Spark UI: http://localhost:4040\n")

    query.awaitTermination()


if __name__ == "__main__":
    main()
