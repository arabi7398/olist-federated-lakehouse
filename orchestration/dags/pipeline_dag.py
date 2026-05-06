"""
Olist Pipeline DAG — Main orchestration DAG
Monitors Spark streaming job and triggers recovery if needed.
"""

from datetime import datetime, timedelta
from airflow import DAG
from airflow.operators.bash import BashOperator
from airflow.operators.python import PythonOperator
from airflow.providers.slack.notifications.slack_webhook import send_slack_webhook_notification
import requests


default_args = {
    "owner": "olist-data-team",
    "depends_on_past": False,
    "email_on_failure": False,
    "retries": 2,
    "retry_delay": timedelta(minutes=5),
    "on_failure_callback": send_slack_webhook_notification(
        slack_webhook_conn_id="slack_webhook",
        text="🚨 Pipeline DAG task failed: {{ task_instance.task_id }}",
    ),
}


def check_spark_streaming(**kwargs):
    """Check if Spark streaming query is active via REST API."""
    try:
        response = requests.get("http://spark:4040/api/v1/applications", timeout=10)
        if response.status_code == 200:
            apps = response.json()
            if apps:
                print(f"✅ Spark streaming active: {len(apps)} application(s)")
                return True
        print("⚠️ No active Spark applications found")
        return False
    except requests.exceptions.ConnectionError:
        print("❌ Cannot connect to Spark UI — job may be down")
        return False


def check_kafka_health(**kwargs):
    """Check if Kafka broker is responsive."""
    import subprocess
    result = subprocess.run(
        ["kafka-broker-api-versions", "--bootstrap-server", "kafka:29092"],
        capture_output=True, text=True, timeout=10,
    )
    if result.returncode == 0:
        print("✅ Kafka broker is healthy")
        return True
    print(f"❌ Kafka health check failed: {result.stderr}")
    return False


with DAG(
    dag_id="olist_pipeline",
    default_args=default_args,
    description="Main Olist pipeline orchestration and health checks",
    schedule_interval="*/5 * * * *",  # Every 5 minutes
    start_date=datetime(2024, 1, 1),
    catchup=False,
    tags=["olist", "monitoring"],
) as dag:

    check_kafka = PythonOperator(
        task_id="check_kafka_health",
        python_callable=check_kafka_health,
    )

    check_spark = PythonOperator(
        task_id="check_spark_streaming",
        python_callable=check_spark_streaming,
    )

    restart_spark = BashOperator(
        task_id="restart_spark_if_down",
        bash_command=(
            "if [ '{{ ti.xcom_pull(task_ids=\"check_spark_streaming\") }}' = 'False' ]; "
            "then echo 'Restarting Spark...'; "
            "docker compose restart spark; "
            "else echo 'Spark is running.'; fi"
        ),
        trigger_rule="all_done",
    )

    check_kafka >> check_spark >> restart_spark
