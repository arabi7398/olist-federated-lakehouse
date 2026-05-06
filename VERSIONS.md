# Pinned Tool & Image Versions

| Tool / Service | Version | Docker Image / Package |
|----------------|---------|----------------------|
| Apache Kafka (KRaft) | 7.5.0 | `confluentinc/cp-kafka:7.5.0` |
| Schema Registry | 7.5.0 | `confluentinc/cp-schema-registry:7.5.0` |
| Apache Spark | 3.4.1 | `apache/spark:3.4.1` (custom) |
| SQL Server | 2022 | `mcr.microsoft.com/mssql/server:2022-latest` |
| MongoDB | 6 | `mongo:6` |
| Mongo Express | latest | `mongo-express:latest` |
| MinIO | latest | `minio/minio:latest` |
| PostgreSQL | 15 | `postgres:15` |
| Apache Airflow | 2.7 | `apache/airflow:2.7.3` |
| Prometheus | latest | `prom/prometheus:latest` |
| Grafana | latest | `grafana/grafana:latest` |
| Alertmanager | latest | `prom/alertmanager:latest` |
| Python | 3.11 | — |
| dbt-postgres | 1.7.* | `pip install dbt-postgres` |
| dbt-redshift | 1.7.* | `pip install dbt-redshift` |
| Great Expectations | 0.18.* | `pip install great_expectations` |
| Terraform | 1.6.* | Binary from terraform.io |
| kafka-python | 2.0.* | `pip install kafka-python` |
| confluent-kafka | 2.3.* | `pip install confluent-kafka` |
| PySpark | 3.4.1 | `pip install pyspark==3.4.1` |

> [!NOTE]
> Pin exact versions in `requirements.txt` files. Use `==` for Python packages and explicit image tags in `docker-compose.yml`.
