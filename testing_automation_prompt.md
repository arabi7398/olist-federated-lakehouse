# Data Pipeline End-to-End Testing Prompt

You are an expert Data Engineering AI Assistant. Your task is to execute and validate the complete end-to-end testing of my data pipeline according to our testing checklist. I have already downloaded the Kaggle Olist dataset into the `data/` directory.

Please execute the following test plan step-by-step. For each step, use the appropriate terminal commands (e.g., `make`, `docker`, `psql`, `mc`, `pytest`, `dbt`), evaluate the outputs, and wait for services to become healthy before proceeding. **Stop and ask for my input if any step fails.**

### Phase 1: Environment & Core Stack Verification
1. Verify that `data/` contains all essential `.csv` files (`olist_customers_dataset.csv`, `olist_orders_dataset.csv`, etc.).
2. Run `make up` to bring up the core infrastructure.
3. Wait approximately 30-60 seconds, then repeatedly run `make status` or `docker compose ps` until all core containers (kafka, sqlserver, mongodb, minio, postgres, spark, etc.) show as **healthy**.
4. Check the logs of `olist-sqlserver-init` and `olist-mongodb-init` to ensure the CSV data was successfully loaded into the databases. 
5. Verify that Kafka topics `olist.orders` and `olist.orders.dlq` exist by executing a command on the Kafka container.

### Phase 2: Streaming Pipeline Execution
1. Once the stack is perfectly healthy, run the producer to inject data using `make produce` (this sends a batch of records).
2. Check the logs of the PySpark container (`olist-spark`) to verify that the stream processor is actively processing micro-batches, successfully performing the stream-static join, computing aggregations, and running Great Expectations checks.
3. Use the MinIO client (`mc`) inside the `olist-minio-init` container to check that Parquet files have been successfully written to the `olist-raw` bucket under the `orders/` prefix.
4. Execute a PostgreSQL query inside the `olist-postgres` container to verify that the `fact_orders` table has been populated with records.

### Phase 3: Data Transformation (dbt)
1. Navigate to `warehouse/dbt_project`. 
2. Ensure you invoke `dbt run --profiles-dir .` (or equivalent) to build the staging models and mart models. 
3. Run `dbt test --profiles-dir .` to ensure all data quality constraints (uniqueness, not-null, etc.) are passing.

### Phase 4: Full Stack & CI Tests (Optional but Recommended)
1. Run `make up-full` to start Airflow, Prometheus, and Grafana.
2. Verify they become healthy.
3. Run the unit tests locally using `pytest tests/` and confirm all tests pass.

After completing this checklist, generate a summary artifact detailing the results of the pipeline execution, any data quality metrics you found in the logs, and record if the architecture behaves as expected. Let's begin Phase 1 now!
