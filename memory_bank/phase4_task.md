# Phase 4 Checklist: Monitoring & Observability

This document serves as the implementation checklist and verification guide for bringing up the pipeline's observability stack (Prometheus + Grafana + Alertmanager).

## 1. Infrastructure Preparation
- `[ ]` Ensure the core stack and `podman-machine` are actively running.
- `[ ]` Verify Docker profile configurations exist for the `monitoring` set (Prometheus, Grafana, Alertmanager) in `docker-compose.yml`.
- `[ ]` Update `.env` to replace `SLACK_WEBHOOK_URL` with a valid testing URL or generic log trap for Alertmanager.

## 2. Bootstrapping the Services
- `[ ]` Execute `podman compose --profile monitoring up -d`.
- `[ ]` Execute `podman ps` and verify `olist-prometheus` (port 9090), `olist-grafana` (port 3000), and `olist-alertmanager` (port 9093) are `Healthy`/`Up`.

## 3. Prometheus Verification (Metrics Collection)
- `[ ]` Access Prometheus UI (`http://localhost:9090/targets`).
- `[ ]` Validate the following targets are registered and showing `UP`:
  - `[ ]` Kafka JMX exporter
  - `[ ]` Spark Metrics / JMX
  - `[ ]` PostgreSQL Exporter (ensure connection to port `5433/5432`)
- `[ ]` Validate rules from `alert_rules.yml` loaded correctly in the Prometheus UI (`Status -> Rules`).

## 4. Grafana Configuration & Dashboards
- `[ ]` Access Grafana UI (`http://localhost:3000`).
- `[ ]` Authenticate (default `admin/admin` or from `.env`).
- `[ ]` Verify the Prometheus Data Source is provisioning automatically and tests successfully.
- `[ ]` Verify `pipeline_dashboard.json` has been automatically provisioned.
- `[ ]` Review dashboard panels to confirm live data ingestion:
  - `[ ]` Kafka Topic Offsets & Lag
  - `[ ]` PySpark Streaming Throughput (Rows/sec)
  - `[ ]` PostgreSQL Connections / Row Counts

## 5. Alerting & Webhooks Test (Alertmanager)
- `[ ]` Inject a simulated failure:
  - Example: Create high consumption lag by executing `--inject-bad-records 5000` on the producer, or deliberately stop the `olist-spark` container.
- `[ ]` Observe Prometheus UI (`http://localhost:9090/alerts`) for alerts transitioning from `Pending` -> `Firing`.
- `[ ]` Verify Alertmanager router logic processes the alert.
- `[ ]` Confirm Alert webhook execution (check webhook trap/logs to see the JSON payload delivered).

## 6. Final Sign-off
- `[ ]` Revert simulated failures and wait for alerts to resolve.
- `[ ]` Confirm the `Current_state.md` and Phase Progress trackers are updated.
