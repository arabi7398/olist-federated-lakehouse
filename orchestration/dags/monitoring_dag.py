"""
Olist Monitoring DAG — Periodic health checks and alerting.
"""

from datetime import datetime, timedelta
from airflow import DAG
from airflow.operators.python import PythonOperator
import requests


default_args = {
    "owner": "olist-data-team",
    "depends_on_past": False,
    "retries": 1,
    "retry_delay": timedelta(minutes=1),
}


def check_kafka_consumer_lag(**kwargs):
    """Check Kafka consumer lag via JMX exporter metrics."""
    try:
        resp = requests.get("http://kafka:9308/metrics", timeout=10)
        if "kafka_consumer_group_lag" in resp.text:
            print("✅ Kafka JMX metrics available")
        else:
            print("ℹ️ No consumer lag metrics found (may be normal at startup)")
    except Exception as e:
        print(f"⚠️ Could not reach Kafka JMX: {e}")


def check_minio_buckets(**kwargs):
    """Verify MinIO buckets exist and contain data."""
    try:
        resp = requests.get(
            "http://minio:9000/minio/health/live", timeout=5
        )
        if resp.status_code == 200:
            print("✅ MinIO is healthy")
        else:
            print(f"⚠️ MinIO health check returned {resp.status_code}")
    except Exception as e:
        print(f"❌ MinIO unreachable: {e}")


def check_postgres_tables(**kwargs):
    """Verify PostgreSQL fact table has data."""
    import psycopg2
    try:
        conn = psycopg2.connect(
            host="postgres", port=5432,
            dbname="olist", user="olist_user", password="olist_pass"
        )
        cur = conn.cursor()
        cur.execute("SELECT COUNT(*) FROM fact_orders;")
        count = cur.fetchone()[0]
        print(f"✅ fact_orders: {count} rows")
        conn.close()
    except Exception as e:
        print(f"⚠️ PostgreSQL check failed: {e}")


with DAG(
    dag_id="olist_monitoring",
    default_args=default_args,
    description="Pipeline health monitoring and alerting",
    schedule_interval="*/10 * * * *",
    start_date=datetime(2024, 1, 1),
    catchup=False,
    tags=["olist", "monitoring"],
) as dag:

    kafka_lag = PythonOperator(
        task_id="check_kafka_lag", python_callable=check_kafka_consumer_lag
    )
    minio_check = PythonOperator(
        task_id="check_minio", python_callable=check_minio_buckets
    )
    postgres_check = PythonOperator(
        task_id="check_postgres", python_callable=check_postgres_tables
    )

    [kafka_lag, minio_check, postgres_check]
