"""
Olist Data Engineering Project — Streaming Utilities
JDBC connection factory, schema definitions, and writer helpers.
"""

import os
import time
import psycopg2
from pyspark.sql import SparkSession


def get_spark_session(app_name: str = "OlistStreamProcessor") -> SparkSession:
    """Create or get SparkSession with required configurations."""
    return (
        SparkSession.builder
        .appName(app_name)
        .config("spark.sql.shuffle.partitions", "4")
        .config("spark.serializer", "org.apache.spark.serializer.KryoSerializer")
        .config("spark.sql.streaming.forceDeleteTempCheckpointLocation", "true")
        # JARs are pre-baked into /opt/spark/jars/ in the Docker image
        .config("spark.jars.packages", "com.microsoft.sqlserver:mssql-jdbc:12.4.2.jre11")
        .getOrCreate()
    )


def get_jdbc_url(host: str, port: str, database: str) -> str:
    """Build PostgreSQL JDBC URL."""
    return f"jdbc:postgresql://{host}:{port}/{database}"


def execute_jdbc_statement(
    jdbc_url: str, user: str, password: str, sql: str,
    max_retries: int = 3, base_delay: float = 2.0
):
    """
    Execute a SQL statement via psycopg2 with exponential backoff retry.
    Used for upsert/merge operations outside of Spark.
    """
    # Extract host, port, dbname from JDBC URL
    # jdbc:postgresql://host:port/dbname
    parts = jdbc_url.replace("jdbc:postgresql://", "").split("/")
    host_port = parts[0].split(":")
    host = host_port[0]
    port = int(host_port[1]) if len(host_port) > 1 else 5432
    dbname = parts[1] if len(parts) > 1 else "olist"

    for attempt in range(1, max_retries + 1):
        try:
            conn = psycopg2.connect(
                host=host,
                port=port,
                dbname=dbname,
                user=user,
                password=password,
            )
            conn.autocommit = True
            with conn.cursor() as cur:
                cur.execute(sql)
            conn.close()
            return
        except Exception as e:
            delay = base_delay * (2 ** (attempt - 1))
            print(f"   ⚠️  JDBC attempt {attempt}/{max_retries} failed: {e}")
            if attempt < max_retries:
                print(f"   Retrying in {delay}s...")
                time.sleep(delay)
            else:
                raise


def get_minio_config() -> dict:
    """Return MinIO/S3 configuration dictionary."""
    return {
        "endpoint": os.getenv("MINIO_ENDPOINT", "http://minio:9000"),
        "access_key": os.getenv("MINIO_ROOT_USER", "minioadmin"),
        "secret_key": os.getenv("MINIO_ROOT_PASSWORD", "minioadmin"),
        "bucket_raw": os.getenv("S3_BUCKET_RAW", "olist-raw"),
        "bucket_checkpoints": os.getenv("S3_BUCKET_CHECKPOINTS", "olist-checkpoints"),
    }
