# V2 Enhancement Implementation Plan: The Federated Lakehouse

This plan outlines the next major evolution of the Olist Data Pipeline, shifting from a traditional Lambda-style architecture to a cutting-edge **Federated Lakehouse**. Because this is a graduation project, a major focus will be placed on **explainability, system stability, and demo-readiness**. 

## User Review Required

> [!IMPORTANT]
> Please review the "Open Questions" section below before approving this plan. Your answers will dictate exactly how we implement the resource limits and cloud mockups.

## Open Questions

1. **Memory Ceiling:** I will be adding memory and CPU limits to *every single container* in `docker-compose.yml` to prevent the WSL/Podman crashes we experienced today. What is the absolute maximum RAM your machine has available to dedicate to Docker/Podman? (e.g., 16GB, 32GB). I will calculate the individual limits based on this total.
2. **Demo Script Scope:** For your graduation project "Quick Demo", how much time will you have? (e.g., 5 minutes, 15 minutes). Should the demo script automate everything with one click, or do you prefer to run commands manually to show the jury what is happening under the hood?
3. **Cloud Focus:** You mentioned Azure Cloud. In the current enhancement plan, we compare Azure Fabric to AWS Redshift. Do you want to physically deploy to Azure for the graduation project, or strictly keep it local via Terraform mocks to avoid cloud costs?

## 1. Educational Breakdown: The "Forgotten" Tech Stack

To defend this architecture to your graduation jury, you must be able to clearly explain *why* these specific technologies were chosen over traditional alternatives. 

### What are we adding and why?

* **CDC (Change Data Capture) via Debezium & PeerDB:**
  * *What it is:* Instead of running heavy batch queries every hour to see what changed in the database, CDC reads the database's internal transaction log (Write-Ahead Log) in real-time.
  * *Why we use it:* It allows us to stream row-level changes (Inserts/Updates/Deletes) from SQL Server and MongoDB into Kafka with near-zero latency and zero impact on the source database performance.
* **ClickHouse (Real-Time OLAP):**
  * *What it is:* An incredibly fast, columnar database designed specifically to run analytical queries over billions of rows in milliseconds.
  * *Why we use it:* PostgreSQL is great for general purpose data warehousing, but ClickHouse is built for real-time dashboards. We will feed data directly from Kafka into ClickHouse using its native `Kafka Engine` to power live metrics.
* **Trino (SQL Federation):**
  * *What it is:* A distributed SQL query engine. It does not store data itself; instead, it queries data where it lives.
  * *Why we use it:* We will have data sitting in PostgreSQL, ClickHouse, and MinIO (Iceberg). Instead of forcing analysts to learn 3 different systems, Trino provides a single SQL interface. You write one SQL query, and Trino intelligently fetches and joins the data across all three systems behind the scenes.
* **Apache Iceberg (The Lakehouse):**
  * *What it is:* An open table format. It makes raw Parquet files sitting in MinIO/S3 act like a real database (with ACID transactions, time-travel, and schema evolution).
  * *Why we use it:* It breaks vendor lock-in. Instead of data being trapped inside Snowflake or Redshift, the data sits openly in MinIO/S3, and engines like Trino or Spark can read it simultaneously.
* **Grafana Alloy:**
  * *What it is:* A vendor-neutral telemetry collector (OpenTelemetry). 
  * *Why we use it:* Instead of having 5 different agents running to collect logs, metrics, and traces, Alloy acts as a single, highly efficient pipeline that scrapes everything and routes it to Prometheus, Loki, and Tempo.
* **Azure Cloud / Azure Fabric:**
  * *What it is:* Microsoft's end-to-end analytics platform.
  * *Why we use it:* We will use Terraform to define what our local architecture would look like if deployed to Azure (using Event Hubs instead of Kafka, ADLS instead of MinIO, and Azure Fabric instead of PostgreSQL/Trino). This proves to the jury that the architecture is cloud-ready.

## 2. Proposed Changes

### [MODIFY] `docker-compose.yml`
> [!WARNING]
> This file will undergo massive changes. 
* **Resource Limits:** I will inject `deploy.resources.limits` (cpus, memory) into all 22 existing containers. High-memory JVM apps (Spark, Kafka) will get hard limits (e.g., `2G`), while lightweight apps (Exporters, Alloy) will get strict micro-limits (e.g., `256M`). This ensures 100% stability.
* **V2 Profile:** I will add the new containers (Debezium, ClickHouse, Trino, Iceberg REST catalog) under a new `--profile v2` flag so you can bring them up separately from the V1 core stack.

### [NEW] `scripts/graduation_demo.ps1`
* **Quick Demo Script:** I will create a highly polished PowerShell script designed specifically for your presentation. It will visually print out ASCII art, start the infrastructure, trigger a mock order, and show the data flowing through Kafka -> PySpark -> MinIO -> PostgreSQL -> Trino in real-time, outputting the final SQL aggregation to the screen to wow the jury.

### [NEW] `terraform/azure/`
* **Cloud Architecture:** I will create Terraform configuration files defining an Azure-native equivalent of our stack (Resource Groups, ADLS Gen2, Event Hubs). These will be set up for `terraform plan` only, serving as "Infrastructure as Code" documentation for the graduation defense without incurring actual billing costs.

## 3. Verification Plan

### Automated Stability Tests
1. Run `docker compose --profile monitoring --profile orchestration up -d`.
2. Run `podman stats` to verify that CPU and Memory hard limits are actively restricting container growth and that total memory consumption stays under your machine's physical limits.

### Graduation Demo Dry-Run
1. Execute `.\scripts\graduation_demo.ps1`.
2. Verify that the script successfully walks through the pipeline narrative without hanging or requiring manual intervention, resulting in a successful Trino federated query output.
