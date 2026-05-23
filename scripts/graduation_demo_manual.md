# Olist Federated Lakehouse: Graduation Demo (Manual Walkthrough)

This guide provides the exact terminal commands and talking points to manually walk your jury through the architecture step-by-step.

> **Pre-requisite:** Ensure the stack is fully running via:
> `docker compose --profile monitoring --profile orchestration --profile lakehouse up -d`

## Step 1: The Producer (Data Source)
* **What to say:** "Our source systems are actively generating order events. Instead of a slow daily batch, we are using Kafka to stream these orders as nested JSON events in real-time."
* **What to show:**
  ```powershell
  podman logs --tail 20 -f olist-producer
  ```
  *(Let it run for 5 seconds to show the JSON output, then press Ctrl+C)*

## Step 2: PySpark Structured Streaming (Ingestion)
* **What to say:** "Here is our PySpark engine consuming those events from Kafka. It explodes the arrays, enriches the data by joining it with our SQL Server customer database, applies watermarking for late data, and upserts it into our Data Warehouse."
* **What to show:**
  ```powershell
  podman logs --tail 20 olist-spark
  ```

## Step 3: PostgreSQL Data Warehouse (Storage)
* **What to say:** "Let's look at the actual data landing in the warehouse. PySpark is performing idempotent upserts so we never duplicate records, guaranteeing exactly-once processing."
* **What to show:**
  ```powershell
  # Query the total count of orders that have arrived
  podman exec -it olist-postgres psql -U olist_user -d olist -c "SELECT COUNT(*) FROM fact_orders;"
  ```

## Step 4: Trino SQL Federation (The Lakehouse)
* **What to say:** "Instead of forcing analysts to move data around, we use Trino. Trino doesn't store data; it federates queries across PostgreSQL, ClickHouse, and Iceberg. Here we will query Trino to aggregate the data on the fly."
* **What to show:**
  ```powershell
  # Execute a federated query via Trino CLI (using JAVA_TOOL_OPTIONS="" to bypass the JMX port conflict)
  podman exec -it -e JAVA_TOOL_OPTIONS="" olist-trino trino --execute "SHOW CATALOGS;"
  ```

## Step 5: Observability Stack (Grafana LGTM)
* **What to say:** "Finally, because system stability is critical, we implemented the Grafana LGTM stack. Alloy acts as our OpenTelemetry collector, feeding Prometheus and Loki."
* **What to show:**
  * Open your browser to `http://localhost:3000`
  * Login with `admin` / `admin`
  * Open the **Olist Pipeline Overview** dashboard and show the live metrics!
