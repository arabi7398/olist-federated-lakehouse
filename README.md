# Olist Brazilian E-Commerce — Data Engineering Project

> Enterprise-grade, **Federated Lakehouse** architecture: **Kafka → PySpark → Iceberg/MinIO → Trino → ClickHouse → dbt**

[![CI](https://github.com/YOUR_ORG/DPro/actions/workflows/ci.yml/badge.svg)](https://github.com/YOUR_ORG/DPro/actions/workflows/ci.yml)

## Architecture

```mermaid
graph TD
    subgraph Sources
        Simulator --> Kafka
        CDC[Debezium/PeerDB] --> Kafka
        SQLServer --> CDC
        MongoDB --> CDC
    end

    subgraph Processing
        Kafka --> Spark[PySpark Streaming]
        Spark --> Iceberg[Iceberg Tables / MinIO]
        Spark --> PG[PostgreSQL Warehouse]
    end

    subgraph "Federation & Analytics"
        Trino --> PG
        Trino --> ClickHouse[Real-time Analytics]
        Trino --> Iceberg
    end

    subgraph Orchestration
        Airflow --> Spark
        Kestra --> Trino
    end
```

## Quick Start

```bash
# 1. Clone & configure
git clone <repo-url> && cd DPro
cp .env.example .env

# 2. Download Olist dataset into data/
kaggle datasets download -d olistbr/brazilian-ecommerce -p data/ --unzip

# 3. Launch core services
make up

# 4. Start producing messages
make produce-loop
```

See [SETUP.md](SETUP.md) for detailed instructions and resource requirements.

## Tech Stack

| Category | Tools |
|----------|-------|
| Ingestion | Apache Kafka (KRaft), Confluent Schema Registry, Avro |
| Processing | PySpark Structured Streaming |
| Storage | MinIO (S3 mock), AWS S3, Amazon Redshift, PostgreSQL |
| Legacy DBs | Microsoft SQL Server, MongoDB |
| Transformation | dbt (data build tool) |
| Orchestration | Apache Airflow |
| Data Quality | Great Expectations |
| Monitoring | Prometheus, Grafana, Alertmanager |
| Infrastructure | Docker Compose, Terraform |
| CI/CD | GitHub Actions |
| Visualization | Power BI |

## Docker Compose Profiles

| Command | Services |
|---------|----------|
| `make up` | Core: Kafka, Schema Registry, SQL Server, MongoDB, MinIO, PostgreSQL, Spark |
| `make up-full` | Core + Monitoring (Prometheus/Grafana) + Orchestration (Airflow) |
| `make up-monitoring` | Add Prometheus, Grafana, Alertmanager |
| `make up-orchestration` | Add Airflow webserver + scheduler |
| `make up-lineage` | Add Marquez (OpenLineage) |

## Project Structure

```
DPro/
├── docker-compose.yml      # 12 services, 3 optional profiles
├── producer/               # Kafka producer (nested JSON, loop mode)
├── streaming/              # PySpark Structured Streaming
├── warehouse/              # Star schema DDL + dbt models
├── orchestration/          # Airflow DAGs
├── monitoring/             # Prometheus/Grafana configs
├── terraform/              # AWS infrastructure as code
├── tests/                  # Unit tests with Spark MemoryStream
├── great_expectations/     # Data quality suites
└── docs/                   # Architecture, demo script, slides
```

## Documentation

- [SETUP.md](SETUP.md) — Prerequisites + step-by-step guide
- [VERSIONS.md](VERSIONS.md) — Pinned tool versions
- [docs/demo_script.md](docs/demo_script.md) — Live demo walkthrough
- [docs/failure_injection_runbook.md](docs/failure_injection_runbook.md) — Resilience testing

## License

This project is for educational and demonstration purposes.
