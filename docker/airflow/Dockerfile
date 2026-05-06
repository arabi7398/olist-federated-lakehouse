FROM apache/airflow:2.7.3

USER root
RUN apt-get update && apt-get install -y --no-install-recommends \
    default-jdk \
    && rm -rf /var/lib/apt/lists/*

USER airflow

RUN pip install --no-cache-dir \
    apache-airflow-providers-apache-spark==4.3.0 \
    apache-airflow-providers-slack==8.0.0 \
    dbt-postgres==1.7.4
