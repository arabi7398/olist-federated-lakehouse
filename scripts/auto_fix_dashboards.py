import json
import urllib.request
import os

PROM_URL = "http://localhost:9090/api/v1/label/__name__/values"

def get_all_metrics():
    req = urllib.request.Request(PROM_URL)
    with urllib.request.urlopen(req) as response:
        res = json.loads(response.read().decode('utf-8'))
        return res.get("data", [])

def find_metric(metrics, patterns):
    for metric in metrics:
        for p in patterns:
            if p in metric:
                return metric
    return None

metrics = get_all_metrics()

# Define mappings: Old Metric -> [List of possible correct metrics to search for]
fixes = {
    "kafka_topic_partition_current_offset": ["kafka_topic_partition_current_offset", "kafka_server_brokertopicmetrics_messagesin_total", "kafka_consumergroup_lag"],
    "kafka_server_brokertopicmetrics_messagesin_total": ["kafka_topic_partition_current_offset", "kafka_server_brokertopicmetrics_messagesin_total"],
    "mongodb_mongod_op_counters_total": ["mongodb_ss_opcounters", "mongodb_op_counters", "mongodb_mongod_op_counters"],
    "mssql_target_server_memory_kb": ["mssql_total_server_memory", "mssql_target_server_memory", "mssql_memory"],
    "minio_node_network_received_bytes_total": ["minio_cluster_network_received_bytes", "minio_node_network_received_bytes"]
}

# Resolve correct metrics
resolved = {}
for old_m, patterns in fixes.items():
    correct = find_metric(metrics, patterns)
    if correct:
        resolved[old_m] = correct
        print(f"✅ Found match for {old_m}: {correct}")
    else:
        print(f"❌ Could not find match for {old_m}")

# Apply to dashboards
dashboard_dir = "monitoring/grafana/dashboards"
for filename in os.listdir(dashboard_dir):
    if not filename.endswith(".json"): continue
    
    filepath = os.path.join(dashboard_dir, filename)
    with open(filepath, "r", encoding="utf-8") as f:
        content = f.read()
        
    for old_m, new_m in resolved.items():
        if old_m in content:
            content = content.replace(old_m, new_m)
            print(f"🔧 Fixed {old_m} -> {new_m} in {filename}")
            
    with open(filepath, "w", encoding="utf-8") as f:
        f.write(content)

print("\n🚀 Dashboard auto-fix complete!")
