import json
import os

# Define standard field configs
def prom_target(expr, refId="A"):
    return {
        "datasource": {"type": "prometheus", "uid": "prometheus"},
        "expr": expr,
        "refId": refId
    }

def make_panel(id_val, title, p_type, targets, gridPos, fieldConfig=None, options=None):
    p = {
        "id": id_val,
        "title": title,
        "type": p_type,
        "gridPos": gridPos,
        "targets": targets,
    }
    if fieldConfig:
        p["fieldConfig"] = fieldConfig
    if options:
        p["options"] = options
    return p

def make_row(id_val, title, gridPos):
    return {
        "id": id_val,
        "title": title,
        "type": "row",
        "gridPos": gridPos,
        "panels": []
    }

panels = []

# --- ROW 1: Streaming Ratio ---
panels.append(make_row(100, "Streaming Pipeline Ratio", {"h": 1, "w": 24, "x": 0, "y": 0}))

panels.append(make_panel(
    101, "Kafka Active Partitions", "stat",
    [prom_target("sum(kafka_topic_partitions)", "A")],
    {"h": 8, "w": 8, "x": 0, "y": 1}
))

panels.append(make_panel(
    102, "Spark Processing (If available via Pushgateway)", "timeseries",
    [prom_target("sum(rate(metrics_spark_records_processed[1m])) or vector(0)", "A")],
    {"h": 8, "w": 8, "x": 8, "y": 1}
))

panels.append(make_panel(
    103, "Database Inserts/Ops Rate", "timeseries",
    [
        prom_target("sum(rate(pg_stat_database_tup_inserted[1m]))", "Postgres"),
        prom_target("sum(rate(mongodb_mongod_op_counters_repl_total{type=\"insert\"}[1m]))", "MongoDB")
    ],
    {"h": 8, "w": 8, "x": 16, "y": 1}
))

# --- ROW 2: PostgreSQL ---
panels.append(make_row(200, "PostgreSQL", {"h": 1, "w": 24, "x": 0, "y": 9}))

panels.append(make_panel(
    201, "Active Connections", "stat",
    [prom_target("sum(pg_stat_activity_count)", "A")],
    {"h": 8, "w": 8, "x": 0, "y": 10}
))

panels.append(make_panel(
    202, "Tuples Inserted/Updated (Rate)", "timeseries",
    [
        prom_target("sum(rate(pg_stat_database_tup_inserted[1m]))", "Inserted"),
        prom_target("sum(rate(pg_stat_database_tup_updated[1m]))", "Updated")
    ],
    {"h": 8, "w": 8, "x": 8, "y": 10}
))

panels.append(make_panel(
    203, "Database Size", "timeseries",
    [prom_target("sum(pg_database_size_bytes) by (datname)", "A")],
    {"h": 8, "w": 8, "x": 16, "y": 10},
    fieldConfig={"defaults": {"unit": "bytes"}}
))

# --- ROW 3: MongoDB ---
panels.append(make_row(300, "MongoDB", {"h": 1, "w": 24, "x": 0, "y": 18}))

panels.append(make_panel(
    301, "Active Connections", "stat",
    [prom_target("sum(mongodb_connections{state=\"current\"})", "A")],
    {"h": 8, "w": 8, "x": 0, "y": 19}
))

panels.append(make_panel(
    302, "Operations Rate", "timeseries",
    [prom_target("sum(rate(mongodb_mongod_op_counters_repl_total[1m])) by (type)", "A")],
    {"h": 8, "w": 8, "x": 8, "y": 19}
))

panels.append(make_panel(
    303, "Storage Data Size", "timeseries",
    [prom_target("sum(mongodb_dbstats_dataSize)", "A")],
    {"h": 8, "w": 8, "x": 16, "y": 19},
    fieldConfig={"defaults": {"unit": "bytes"}}
))

# --- ROW 4: SQL Server ---
panels.append(make_row(400, "SQL Server", {"h": 1, "w": 24, "x": 0, "y": 27}))

panels.append(make_panel(
    401, "Batch Requests (Total)", "timeseries",
    [prom_target("sum(rate(mssql_batch_requests_total[1m]))", "A")],
    {"h": 8, "w": 8, "x": 0, "y": 28}
))

panels.append(make_panel(
    402, "Buffer Cache Hit Ratio", "timeseries",
    [prom_target("sum(mssql_buffer_cache_hit_ratio)", "A")],
    {"h": 8, "w": 8, "x": 8, "y": 28},
    fieldConfig={"defaults": {"unit": "percentunit"}}
))

panels.append(make_panel(
    403, "Target Server Memory", "timeseries",
    [prom_target("sum(mssql_memory_utilization_percentage) * 1024", "A")],
    {"h": 8, "w": 8, "x": 16, "y": 28},
    fieldConfig={"defaults": {"unit": "bytes"}}
))

# --- ROW 5: MinIO (Data Lake) ---
panels.append(make_row(500, "MinIO Data Lake", {"h": 1, "w": 24, "x": 0, "y": 36}))

panels.append(make_panel(
    501, "Total Storage Usage", "timeseries",
    [prom_target("sum(minio_cluster_capacity_usable_free_bytes) / sum(minio_cluster_capacity_usable_total_bytes)", "A")],
    {"h": 8, "w": 8, "x": 0, "y": 37},
    fieldConfig={"defaults": {"unit": "percentunit"}}
))

panels.append(make_panel(
    502, "Total Objects", "stat",
    [prom_target("sum(minio_cluster_usage_object_total)", "A")],
    {"h": 8, "w": 8, "x": 8, "y": 37}
))

panels.append(make_panel(
    503, "S3 Traffic Received", "timeseries",
    [prom_target("sum(rate(minio_s3_traffic_received_bytes[1m]))", "A")],
    {"h": 8, "w": 8, "x": 16, "y": 37},
    fieldConfig={"defaults": {"unit": "Bps"}}
))

# Compile Dashboard
dashboard = {
    "uid": "unified-databases",
    "title": "Database & Streaming Overview",
    "tags": ["databases", "streaming", "spark", "kafka", "minio"],
    "style": "dark",
    "timezone": "browser",
    "schemaVersion": 38,
    "panels": panels,
    "time": {"from": "now-1h", "to": "now"},
    "refresh": "5s"
}

out_path = 'monitoring/grafana/dashboards/db_streaming_overview.json'
with open(out_path, 'w') as f:
    json.dump(dashboard, f, indent=2)

print(f"Generated unified dashboard at {out_path}")
