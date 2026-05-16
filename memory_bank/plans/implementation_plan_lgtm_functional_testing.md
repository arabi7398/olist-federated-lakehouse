# LGTM Stack Functional Testing -- Implementation Plan

> **Phase:** 4 Completion (Monitoring & Observability)  
> **Current Status:** 80% (container-level only)  
> **Target:** 100% (functional validation + dashboard upgrade)  
> **Date:** 2026-05-16  
> **Conversation:** `b54445dd-7a65-4875-aa29-624698f77857`

---

## Problem Statement

The LGTM observability stack (Loki, Grafana, Tempo, Alloy, Prometheus, Alertmanager) has been
deployed since **2026-05-09** (Conversation 8), but only verified at the **container-health** level
(`podman ps` showing "running"). No functional testing was ever performed to confirm that:

1. Logs flow from containers through Alloy into Loki and are queryable in Grafana
2. Traces can be injected via OTLP and retrieved from Tempo via Grafana
3. Prometheus scrape targets are returning real metrics data
4. Alert rules are loaded and actively evaluating
5. The Grafana dashboard provides meaningful observability (currently only 1 panel)

---

## User Review Required

> [!WARNING]
> **Alloy Docker Socket Risk**: The Alloy container mounts `/var/run/docker.sock` (line 449 of
> `docker-compose.yml`) for container log discovery. On **Podman/WSL2**, this Unix socket may not
> exist at that path. If Alloy cannot connect to the container runtime, the entire logs pipeline
> (Alloy -> Loki -> Grafana) will fail silently. A fallback plan is included in Phase 2.

> [!IMPORTANT]
> **RAM Budget**: Running core (13 containers, ~5.3GB) + monitoring (8 containers, ~1.8GB) totals
> ~7.1GB. The 16GB machine has ~3.9GB headroom. **Do NOT run lakehouse, orchestration, or ML
> profiles simultaneously** during this test.

---

## Current Configuration Inventory

### Monitoring Stack Components

| Container | Image | Memory Limit | Port | Config File |
|-----------|-------|-------------|------|-------------|
| `olist-prometheus` | `prom/prometheus:latest` | 256M | 9090 | `monitoring/prometheus/prometheus.yml` |
| `olist-grafana` | `grafana/grafana:latest` | 256M | 3000 | `monitoring/grafana/provisioning/` |
| `olist-alertmanager` | `prom/alertmanager:latest` | 128M | 9093 | `monitoring/alertmanager/alertmanager.yml` |
| `olist-loki` | `grafana/loki:3.0.0` | 256M | 3100 | Default `local-config.yaml` |
| `olist-tempo` | `grafana/tempo:2.4.1` | 256M | 3200, 4317 | `monitoring/tempo/tempo.yaml` |
| `olist-alloy` | `grafana/alloy:v1.3.1` | 256M | 12345 | `monitoring/alloy/config.alloy` |
| `olist-node-exporter` | `prom/node-exporter:latest` | 128M | 9100 | CLI args |
| `olist-kafka-exporter` | `bitnami/kafka-exporter:1.7.0` | 128M | 9308 | ENV vars |
| `olist-pushgateway` | `prom/pushgateway:latest` | 128M | 9091 | None |

### Prometheus Scrape Targets (4 jobs)

| Job | Target | Metric Source |
|-----|--------|---------------|
| `prometheus` | `localhost:9090` | Self-monitoring |
| `spark-pushgateway` | `pushgateway:9091` | Spark batch metrics (if pushed) |
| `kafka-jmx` | `kafka-exporter:9308` | Kafka broker/consumer metrics |
| `node-exporter` | `node-exporter:9100` | System CPU/memory/disk |

### Alert Rules (4 rules in `alert_rules.yml`)

| Alert | Expression | Severity | For |
|-------|-----------|----------|-----|
| `KafkaLagHigh` | `kafka_consumer_group_lag > 1000` | warning | 5m |
| `SparkBatchSlow` | `spark_streaming_batch_duration_seconds > 30` | warning | 3m |
| `SparkStreamingDown` | `up{job="spark-pushgateway"} == 0` | critical | 2m |
| `ServiceDown` | `up == 0` | critical | 2m |

### Grafana Datasources (3 auto-provisioned)

| Datasource | Type | URL | Default |
|------------|------|-----|---------|
| Prometheus | `prometheus` | `http://prometheus:9090` | Yes |
| Loki | `loki` | `http://loki:3100` | No |
| Tempo | `tempo` | `http://tempo:3200` | No |

### Current Dashboard

`monitoring/grafana/dashboards/olist_pipeline.json` -- **1 panel only**:
- **Kafka Message Rate** (`sum(rate(kafka_server_brokertopicmetrics_messagesin_total[5m]))`)

### Alloy Pipeline Config (`config.alloy`)

```
Logs:   discovery.docker -> discovery.relabel -> loki.source.docker -> loki.write (http://loki:3100)
Traces: otelcol.receiver.otlp (0.0.0.0:4317) -> otelcol.exporter.otlp (tempo:4317)
```

**Critical**: Both `discovery.docker` and `loki.source.docker` use `unix:///var/run/docker.sock`.

---

## Proposed Changes

### Test Execution Plan (5 Phases)

---

### Phase 1: Metrics Pipeline Validation

**Goal**: Confirm Prometheus is actively scraping targets and Grafana can render the data.

#### Steps

1. **Start the stack**:
   ```powershell
   # Sequential startup (core + monitoring only)
   podman compose up -d
   podman compose --profile monitoring up -d
   ```

2. **Prometheus health check**:
   ```
   GET http://localhost:9090/-/healthy
   Expected: 200 OK "Prometheus Server is Healthy."
   ```

3. **Scrape targets check**:
   ```
   GET http://localhost:9090/api/v1/targets
   Expected: activeTargets array with state="up" for at least prometheus, kafka-exporter, node-exporter
   ```

4. **Query validation** (confirm actual metrics exist):
   ```
   GET http://localhost:9090/api/v1/query?query=up
   Expected: result array with value [timestamp, "1"] for active targets
   ```

5. **Grafana health check**:
   ```
   GET http://localhost:3000/api/health
   Expected: {"database":"ok"}
   ```

6. **Grafana datasource check**:
   ```
   GET http://localhost:3000/api/datasources (auth: admin/admin)
   Expected: 3 datasources (Prometheus, Loki, Tempo)
   ```

7. **Grafana Prometheus query test**:
   ```
   POST http://localhost:3000/api/ds/query (auth: admin/admin)
   Body: query "up" against Prometheus datasource
   Expected: Non-empty data frames
   ```

#### Pass Criteria
- [ ] Prometheus returns 200 on health endpoint
- [ ] At least 3/4 scrape targets show `state: "up"`
- [ ] `up` query returns non-zero results
- [ ] Grafana health returns `database: ok`
- [ ] Grafana lists all 3 datasources

---

### Phase 2: Logs Pipeline Validation (Alloy -> Loki -> Grafana)

**Goal**: Confirm container logs flow through Alloy into Loki and are queryable.

#### Pre-check: Docker Socket Availability

```powershell
# Check if Alloy can see the Docker socket
podman exec olist-alloy ls -la /var/run/docker.sock
```

**If socket missing** (likely on Podman/WSL2), apply fallback:

##### Fallback Option A: Podman Socket Forwarding
```yaml
# In docker-compose.yml, change Alloy volume mount:
volumes:
  - /run/podman/podman.sock:/var/run/docker.sock:ro
```

##### Fallback Option B: Static File-Based Log Collection
Replace `config.alloy` log collection with file-based scraping instead of Docker discovery.

#### Steps

1. **Loki readiness check**:
   ```
   GET http://localhost:3100/ready
   Expected: "ready"
   ```

2. **Alloy readiness check**:
   ```
   GET http://localhost:12345/-/ready
   Expected: 200 OK
   ```

3. **Alloy component status** (check for Docker discovery errors):
   ```
   GET http://localhost:12345/api/v0/web/components
   Expected: All components in "healthy" state
   ```

4. **Query Loki for container logs**:
   ```
   GET http://localhost:3100/loki/api/v1/query_range?query={container=~".+"}&limit=10
   Expected: Non-empty result streams with log lines
   ```

5. **Query Loki via Grafana**:
   ```
   POST http://localhost:3000/api/ds/query (auth: admin/admin)
   Body: LogQL query "{container=~'.+'}" against Loki datasource
   Expected: Log data frames returned
   ```

#### Pass Criteria
- [ ] Loki returns "ready"
- [ ] Alloy returns 200 on ready endpoint
- [ ] Alloy components are healthy (no Docker socket errors)
- [ ] Loki returns log entries for at least 1 container
- [ ] Grafana can query Loki datasource successfully

---

### Phase 3: Traces Pipeline Validation (OTLP -> Tempo -> Grafana)

**Goal**: Inject a synthetic trace via OTLP and retrieve it from Tempo.

#### Steps

1. **Tempo readiness check**:
   ```
   GET http://localhost:3200/ready
   Expected: "ready" (200)
   ```

2. **Inject a synthetic OTLP trace** via Alloy's gRPC endpoint:
   ```powershell
   # Using curl to send a minimal OTLP trace via HTTP
   # Tempo also accepts OTLP HTTP on port 4318, but we have 4317 (gRPC) exposed
   # Alternative: send directly to Tempo's OTLP HTTP receiver
   podman exec olist-tempo wget -q -O- http://localhost:3200/api/echo
   ```

   Or inject via Alloy OTLP endpoint (port 4317 gRPC):
   ```powershell
   # Generate a trace ID and push a synthetic span
   # This requires an OTLP-compatible tool or a simple Python script
   ```

   **Simplest approach**: Check if Tempo has received ANY traces from Alloy forwarding:
   ```
   GET http://localhost:3200/api/search?limit=5
   Expected: traces array (may be empty if no instrumented services)
   ```

3. **Query Tempo via Grafana**:
   ```
   POST http://localhost:3000/api/ds/query (auth: admin/admin)
   Body: Tempo search query
   Expected: Datasource responds without errors (empty results acceptable -- no apps are instrumented)
   ```

#### Pass Criteria
- [ ] Tempo returns "ready"
- [ ] Tempo API responds to search queries without errors
- [ ] Grafana Tempo datasource is reachable and queryable
- [ ] (Stretch) Synthetic trace visible in Tempo

#### Note
No application is currently instrumented with OpenTelemetry, so traces may be empty. The key
validation is that the **pipeline is functional** (Alloy OTLP receiver -> Tempo storage -> Grafana
query). A stretch goal would be to inject a synthetic trace via a Python script.

---

### Phase 4: Alerting Pipeline Validation

**Goal**: Confirm Alertmanager is healthy, rules are loaded, and evaluation is occurring.

#### Steps

1. **Alertmanager health check**:
   ```
   GET http://localhost:9093/-/healthy
   Expected: 200 "OK"
   ```

2. **Check loaded alert rules**:
   ```
   GET http://localhost:9090/api/v1/rules
   Expected: groups array containing "olist_pipeline_alerts" with 4 rules
   ```

3. **Check rule evaluation state**:
   ```
   GET http://localhost:9090/api/v1/rules?type=alert
   Expected: Each rule has "state" field (inactive/pending/firing)
   ```

4. **Active alerts check**:
   ```
   GET http://localhost:9093/api/v2/alerts
   Expected: Array (empty = good, means no alerts firing)
   ```

5. **Expected alert states** (with only core + monitoring running):
   - `KafkaLagHigh` -- likely **inactive** (no consumer lag without Spark)
   - `SparkBatchSlow` -- likely **inactive** (no Spark metrics pushed)
   - `SparkStreamingDown` -- likely **firing** (pushgateway up but no Spark metrics)
   - `ServiceDown` -- likely **inactive** (all monitoring targets up)

#### Pass Criteria
- [ ] Alertmanager returns 200 on health endpoint
- [ ] 4 alert rules loaded in Prometheus
- [ ] Rules show valid evaluation states (inactive/pending/firing)
- [ ] At least `SparkStreamingDown` is in firing state (validates evaluation works)

---

### Phase 5: Dashboard Enhancement

**Goal**: Upgrade the Grafana dashboard from 1 panel to 6 panels for comprehensive observability.

#### [MODIFY] [olist_pipeline.json](file:///c:/Users/Omar%20Aly/Downloads/DPro/monitoring/grafana/dashboards/olist_pipeline.json)

Current state: 1 panel (Kafka Message Rate)

Proposed 6-panel layout:

| # | Panel | Type | Datasource | Query | Grid Position |
|---|-------|------|-----------|-------|---------------|
| 1 | **Kafka Message Rate** | Time Series | Prometheus | `sum(rate(kafka_server_brokertopicmetrics_messagesin_total[5m]))` | Row 1, Left (existing) |
| 2 | **Service Health** | Stat | Prometheus | `count(up == 1)` / `count(up)` | Row 1, Right |
| 3 | **Container Log Volume** | Time Series | Loki | `sum(rate({container=~".+"}[5m])) by (container)` | Row 2, Left |
| 4 | **Recent Error Logs** | Logs | Loki | `{container=~".+"} \|~ "(?i)error\|exception\|fatal"` | Row 2, Right |
| 5 | **Active Alerts** | Stat | Prometheus | `count(ALERTS{alertstate="firing"})` | Row 3, Left |
| 6 | **System Resources** | Time Series | Prometheus | `node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes * 100` | Row 3, Right |

#### Layout Grid (24-column Grafana grid)

```
Row 1 (y=0):  [Kafka Message Rate: w=12, x=0] [Service Health: w=12, x=12]
Row 2 (y=8):  [Container Log Volume: w=12, x=0] [Recent Errors: w=12, x=12]
Row 3 (y=16): [Active Alerts: w=12, x=0] [System Resources: w=12, x=12]
```

#### Pass Criteria
- [ ] Dashboard JSON updated with 6 panels
- [ ] Dashboard renders in Grafana without errors
- [ ] Prometheus panels show data (at least Service Health and System Resources)
- [ ] Loki panels respond (may show "no data" if Alloy log collection fails)

---

### [NEW] [test_lgtm_stack.ps1](file:///c:/Users/Omar%20Aly/Downloads/DPro/scripts/test_lgtm_stack.ps1)

Automated PowerShell script that runs all 5 phases and produces a pass/fail summary.

**Structure**:
- Phase 1: `Test-Metrics` function -- HTTP checks to Prometheus and Grafana
- Phase 2: `Test-Logs` function -- Alloy socket check, Loki query, Grafana Loki query
- Phase 3: `Test-Traces` function -- Tempo readiness, search API, Grafana Tempo query
- Phase 4: `Test-Alerting` function -- Alertmanager health, rules count, evaluation state
- Phase 5: Report generation -- Summary table with pass/fail per phase

**Rules**:
- ASCII-only (Scripting Rule #1)
- `$($var)` subexpression syntax (Scripting Rule #2)
- No `$Args` parameter name (Scripting Rule #6)
- UTF-8 without BOM encoding (Scripting Rule #4)

---

## Verification Plan

### Automated Tests
```powershell
# Run the full LGTM test suite
.\scripts\test_lgtm_stack.ps1
```

Expected output: 5-phase summary table with pass/fail status for each check.

### Manual Verification
- Open Grafana at `http://localhost:3000` (admin/admin)
- Navigate to "Olist Pipeline Overview" dashboard
- Confirm all 6 panels render (some may show "No data" for Loki panels if Alloy socket fails)
- Navigate to Explore -> Select Loki datasource -> Run `{container=~".+"}` query
- Navigate to Explore -> Select Tempo datasource -> Run a search

### Browser Validation
- Screenshot the 6-panel dashboard for documentation
- Verify Prometheus Targets page shows UP/DOWN status

---

## Risk Mitigation

| Risk | Likelihood | Mitigation |
|------|-----------|------------|
| Alloy Docker socket unavailable | HIGH | Fallback to Podman socket or file-based collection |
| Tempo empty (no instrumented apps) | CERTAIN | Accept empty results; validate pipeline connectivity only |
| SparkStreamingDown alert firing | CERTAIN | Expected behavior when Spark not running; validates alerting works |
| RAM pressure with 21 containers | LOW | Budget confirmed: ~7.1GB of 16GB used |
| Loki default config issues | MEDIUM | Using built-in `local-config.yaml`; may need custom config if ingestion fails |

---

## Files Summary

| File | Action | Purpose |
|------|--------|---------|
| `monitoring/grafana/dashboards/olist_pipeline.json` | MODIFY | Upgrade from 1 panel to 6 panels |
| `scripts/test_lgtm_stack.ps1` | NEW | Automated 5-phase test script |
| `monitoring/alloy/config.alloy` | MAYBE MODIFY | Fallback if Docker socket unavailable |
| `docker-compose.yml` | MAYBE MODIFY | Alloy volume mount change for Podman socket |
