import json
import sys

with open('monitoring/grafana/dashboards/olist_pipeline.json', 'r') as f:
    dashboard = json.load(f)

# Clear existing panels
dashboard['panels'] = []

# Define standard field configs
prom_target = lambda expr, refId: {
    "datasource": {"type": "prometheus", "uid": "prometheus"},
    "expr": expr,
    "refId": refId
}

loki_target = lambda expr, refId: {
    "datasource": {"type": "loki", "uid": "loki"},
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

# 1. Kafka Message Rate
p1 = make_panel(
    id_val=1,
    title="Kafka Message Rate",
    p_type="timeseries",
    targets=[prom_target("sum(rate(kafka_server_brokertopicmetrics_messagesin_total[5m]))", "A")],
    gridPos={"h": 8, "w": 12, "x": 0, "y": 0}
)

# 2. Service Health
p2 = make_panel(
    id_val=2,
    title="Service Health",
    p_type="stat",
    targets=[prom_target("count(up == 1) / count(up)", "A")],
    gridPos={"h": 8, "w": 12, "x": 12, "y": 0},
    fieldConfig={
        "defaults": {
            "unit": "percentunit",
            "thresholds": {
                "mode": "absolute",
                "steps": [
                    {"color": "red", "value": None},
                    {"color": "yellow", "value": 0.8},
                    {"color": "green", "value": 1.0}
                ]
            }
        }
    }
)

# 3. Container Log Volume
p3 = make_panel(
    id_val=3,
    title="Container Log Volume",
    p_type="timeseries",
    targets=[loki_target('sum(rate({container=~".+"}[5m])) by (container)', "A")],
    gridPos={"h": 8, "w": 12, "x": 0, "y": 8}
)

# 4. Recent Error Logs
p4 = make_panel(
    id_val=4,
    title="Recent Error Logs",
    p_type="logs",
    targets=[loki_target('{container=~".+"} |~ "(?i)error|exception|fatal"', "A")],
    gridPos={"h": 8, "w": 12, "x": 12, "y": 8}
)

# 5. Active Alerts
p5 = make_panel(
    id_val=5,
    title="Active Alerts",
    p_type="stat",
    targets=[prom_target('count(ALERTS{alertstate="firing"})', "A")],
    gridPos={"h": 8, "w": 12, "x": 0, "y": 16},
    fieldConfig={
        "defaults": {
            "color": {"mode": "thresholds"},
            "thresholds": {
                "mode": "absolute",
                "steps": [
                    {"color": "green", "value": None},
                    {"color": "red", "value": 1}
                ]
            }
        }
    }
)

# 6. System Resources
p6 = make_panel(
    id_val=6,
    title="System Resources (Memory Available %)",
    p_type="timeseries",
    targets=[prom_target('node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes * 100', "A")],
    gridPos={"h": 8, "w": 12, "x": 12, "y": 16},
    fieldConfig={
        "defaults": {
            "unit": "percent",
            "thresholds": {
                "mode": "absolute",
                "steps": [
                    {"color": "red", "value": None},
                    {"color": "yellow", "value": 10},
                    {"color": "green", "value": 30}
                ]
            }
        }
    }
)

# 7. Database Logs (Raw)
p7 = make_panel(
    id_val=7,
    title="Raw Database Logs",
    p_type="logs",
    targets=[loki_target('{container=~"olist-postgres|olist-sqlserver|olist-mongodb"}', "A")],
    gridPos={"h": 10, "w": 24, "x": 0, "y": 24}
)

dashboard['panels'] = [p1, p2, p3, p4, p5, p6, p7]

with open('monitoring/grafana/dashboards/olist_pipeline.json', 'w') as f:
    json.dump(dashboard, f, indent=2)

print("Dashboard updated successfully.")
