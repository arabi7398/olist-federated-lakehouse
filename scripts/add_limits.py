import re

limits = {
    'olist-kafka': ('1.0', '750M'),
    'olist-schema-registry': ('0.5', '512M'),
    'olist-kafka-init': ('0.5', '256M'),
    'olist-sqlserver': ('1.0', '1G'),
    'olist-sqlserver-init': ('0.5', '256M'),
    'olist-mongodb': ('0.5', '512M'),
    'olist-mongo-express': ('0.2', '256M'),
    'olist-mongodb-init': ('0.2', '256M'),
    'olist-minio': ('0.5', '512M'),
    'olist-minio-init': ('0.2', '256M'),
    'olist-postgres': ('0.5', '512M'),
    'olist-spark': ('1.0', '1G'),
    'olist-producer': ('0.5', '256M'),
    
    'olist-prometheus': ('0.5', '256M'),
    'olist-grafana': ('0.5', '256M'),
    'olist-alertmanager': ('0.2', '128M'),
    'olist-loki': ('0.5', '256M'),
    'olist-tempo': ('0.5', '256M'),
    'olist-alloy': ('0.5', '256M'),
    'olist-node-exporter': ('0.2', '128M'),
    'olist-kafka-exporter': ('0.2', '128M'),
    'olist-pushgateway': ('0.2', '128M'),
    
    'olist-airflow-webserver': ('0.5', '512M'),
    'olist-airflow-scheduler': ('0.5', '512M'),
    'olist-airflow-init': ('0.5', '256M'),
    
    'olist-marquez': ('0.5', '512M'),
    
    'olist-debezium': ('0.5', '750M'),
    'olist-clickhouse': ('1.0', '750M'),
    'olist-trino': ('1.0', '750M')
}

with open('docker-compose.yml', 'r', encoding='utf-8') as f:
    lines = f.readlines()

new_lines = []
in_service = False
current_service = None
indent = "    "

for line in lines:
    new_lines.append(line)
    
    m = re.match(r'^(\s+)container_name:\s*(.+)$', line)
    if m:
        indent = m.group(1)
        c_name = m.group(2).strip()
        if c_name in limits:
            cpu, mem = limits[c_name]
            deploy_block = f"""{indent}deploy:
{indent}  resources:
{indent}    limits:
{indent}      cpus: '{cpu}'
{indent}      memory: {mem}
"""
            new_lines.append(deploy_block)

with open('docker-compose.yml', 'w', encoding='utf-8') as f:
    f.writelines(new_lines)

print("Added resource limits to docker-compose.yml")
