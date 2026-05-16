from docx import Document
from docx.shared import Pt, RGBColor
from docx.enum.text import WD_ALIGN_PARAGRAPH

def generate_word():
    doc = Document()

    # Style helper
    def add_bullet(p_target, text, level=0, bold_prefix=None):
        p = doc.add_paragraph(style='List Bullet' if level == 0 else 'List Bullet 2')
        if bold_prefix:
            run = p.add_run(bold_prefix)
            run.bold = True
        p.add_run(text)

    # Title
    title = doc.add_heading('Olist Federated Lakehouse & AI Modernization', 0)
    title.alignment = WD_ALIGN_PARAGRAPH.CENTER

    # 1. Project Overview
    doc.add_heading('1. Project Overview', level=1)
    doc.add_paragraph(
        "The Olist Federated Lakehouse is a production-grade data engineering ecosystem designed to unify "
        "fragmented e-commerce data. It provides a Single Source of Truth by integrating SQL Server, MongoDB, "
        "and various analytical engines into a cohesive architecture."
    )

    # 2. Architecture Evolution (V1 vs V2)
    doc.add_heading('2. Architecture Evolution (V1 vs V2)', level=1)
    doc.add_paragraph(
        "The project progressed from a core streaming foundation to a sophisticated federated lakehouse. "
        "Below is a comparison of the architectural tiers:"
    )

    # Comparison Table
    table = doc.add_table(rows=1, cols=3)
    table.style = 'Table Grid'
    hdr_cells = table.rows[0].cells
    hdr_cells[0].text = 'Feature'
    hdr_cells[1].text = 'V1 (Core Pipeline)'
    hdr_cells[2].text = 'V2 (Federated Lakehouse)'

    comparison_data = [
        ('Ingestion', 'Batch-to-Stream (Producer)', 'Real-time CDC (Debezium)'),
        ('Consistency', 'Eventual Consistency', 'ACID Transactions (Iceberg)'),
        ('Latency', 'Minutes (Postgres Warehouse)', 'Sub-second (ClickHouse MVs)'),
        ('Querying', 'Siloed (Postgres only)', 'Federated (Trino Gateway)'),
        ('AI/ML', 'Static Stubs', 'Native LLM (Llama.cpp)'),
        ('Infra', 'Local Containers', 'Azure AKS & GitOps (Helm)')
    ]

    for feat, v1, v2 in comparison_data:
        row_cells = table.add_row().cells
        row_cells[0].text = feat
        row_cells[1].text = v1
        row_cells[2].text = v2

    # 3. Component Deep-Dive: Jobs & Design Changes
    doc.add_heading('3. Component Deep-Dive: Jobs & Design Changes', level=1)
    
    components = [
        ("Apache Kafka (KRaft)", 
         "Acting as the central message bus for all event streams.",
         "V1 utilized a manual Python producer. V2 transitioned to automated Change Data Capture (CDC) via Debezium for higher reliability."),
        ("Apache Spark", 
         "The distributed compute engine for stream processing and quality validation.",
         "Evolved from basic stream-static joins to handling complex deduplication and supporting Apache Iceberg table formats."),
        ("PostgreSQL", 
         "The operational Star Schema data warehouse.",
         "V1 was the primary analytical destination. In V2, it serves as a federated source within the Trino ecosystem."),
        ("MinIO (S3 Mock)", 
         "The scalable object storage for the Data Lake.",
         "Transitioned from hosting raw Parquet files to supporting Apache Iceberg for ACID-compliant lakehouse operations."),
        ("ClickHouse", 
         "The high-performance analytical database.",
         "Introduced in V2 to provide sub-second query performance on materialized views for real-time dashboards."),
        ("Trino (formerly PrestoSQL)", 
         "The federated query engine and abstraction layer.",
         "Added in V2 to allow cross-source SQL queries joining MongoDB, Postgres, and Iceberg in a single execution."),
        ("Debezium (CDC)", 
         "Change Data Capture service listening to database transaction logs.",
         "A V2 enhancement that replaced manual ingestion, ensuring zero data loss and exact replication from source to lake."),
        ("Llama.cpp (AI Layer)", 
         "Host-native LLM inference server with Vulkan acceleration.",
         "Added in V2 to enable predictive analytics and sentiment analysis directly on the federated data streams."),
        ("Airflow / Kestra", 
         "Workflow orchestration and pipeline management.",
         "V1 used Airflow for batch scheduling. V2 introduces Kestra for event-driven, low-latency workflow triggers.")
    ]

    for name, job, change in components:
        doc.add_heading(name, level=2)
        add_bullet(doc, job, bold_prefix="Role: ")
        add_bullet(doc, change, bold_prefix="Evolution: ")

    # 4. Security & Governance (The Hardened Stack)
    doc.add_heading('4. Security & Governance (Hardening)', level=1)
    add_bullet(doc, "Implementation of Kafka ACLs and SASL/PLAIN authentication for secure message transit.", bold_prefix="Authentication: ")
    add_bullet(doc, "RBAC (Role-Based Access Control) defined at the Trino level to restrict sensitive data access.", bold_prefix="Authorization: ")
    add_bullet(doc, "Utilization of Azure Key Vault and Docker Secrets to eliminate plaintext passwords from .env files.", bold_prefix="Secrets Management: ")

    # 5. Component Design & Traffic Flow
    doc.add_heading('5. Component Design & Traffic Flow', level=1)
    doc.add_paragraph("The system follows a 'Medallion Architecture' to ensure data quality and lineage:")
    
    add_bullet(doc, "Data lands as raw JSON in S3/MinIO (Bronze Layer).", bold_prefix="Bronze Layer: ")
    add_bullet(doc, "Data is cleaned and upserted into PostgreSQL (Silver Layer).", bold_prefix="Silver Layer: ")
    add_bullet(doc, "Analytical views and KPIs are materialised in ClickHouse (Gold Layer).", bold_prefix="Gold Layer: ")

    doc.add_heading('Data Traffic Specs:', level=2)
    add_bullet(doc, "10-20 messages/second (simulated real-time throughput).", bold_prefix="Producer Rate: ")
    add_bullet(doc, "604,000+ records indexed for sub-second analytical retrieval.", bold_prefix="ClickHouse Volume: ")
    add_bullet(doc, "3 partitions for high-throughput parallel processing.", bold_prefix="Kafka Partitions: ")

    # 6. Future Roadmap
    doc.add_heading('6. Future Roadmap', level=1)
    add_bullet(doc, "Expanding the AI layer for real-time order anomaly detection and fraud prevention.", bold_prefix="Intelligent Monitoring: ")
    add_bullet(doc, "Migrating the Trino gateway to a multi-region Azure configuration for high availability.", bold_prefix="Multi-Region Scaling: ")
    add_bullet(doc, "Integrating Apache Flink for sub-second stateful stream processing of logistics data.", bold_prefix="Real-Time Analytics+: ")

    # 7. Reports Generated
    doc.add_heading('7. Reports & Validation Results', level=1)
    
    doc.add_heading('dbt Transformation Report:', level=2)
    doc.add_paragraph("Total Tests Run: 13 | Passed: 13 | Failed: 0 | Warnings: 0")
    add_bullet(doc, "Verified row-level uniqueness and referential integrity.")
    add_bullet(doc, "Confirmed aggregation logic for Daily Sales KPI.")

    doc.add_heading('Great Expectations (GE) Validation:', level=2)
    doc.add_paragraph("Automated checks integrated into every 10th Spark batch:")
    add_bullet(doc, "order_id uniqueness and non-null constraints: PASSED")
    add_bullet(doc, "Price range validation (0 - 100,000): PASSED")
    add_bullet(doc, "Status allowed-values check (delivered, shipped, etc.): PASSED")

    # 8. Operational Commands & Deployment
    doc.add_heading('8. Operational Commands & Deployment', level=1)
    
    doc.add_heading('Local Stack Startup (Sequential):', level=2)
    code_block = doc.add_paragraph()
    run = code_block.add_run(r".\scripts\start_sequentially.ps1")
    run.font.name = 'Courier New'
    doc.add_paragraph("This script boots the 26+ containers in 5 distinct layers to prevent host resource exhaustion.")

    doc.add_heading('Full Pipeline Verification:', level=2)
    code_block = doc.add_paragraph()
    run = code_block.add_run(r".\verify_all_services.ps1")
    run.font.name = 'Courier New'
    doc.add_paragraph("Performs health checks on all endpoints, including MinIO API, Airflow UI, and Postgres data counts.")

    doc.add_heading('Azure Infrastructure Provisioning:', level=2)
    code_block = doc.add_paragraph()
    run = code_block.add_run("cd terraform/azure\nterraform init\nterraform apply")
    run.font.name = 'Courier New'

    doc.add_heading('Helm Deployment:', level=2)
    code_block = doc.add_paragraph()
    run = code_block.add_run("helm install olist-lakehouse ./charts/olist-lakehouse -f values-azure.yaml")
    run.font.name = 'Courier New'

    # 9. Conclusion
    doc.add_heading('9. Conclusion', level=1)
    doc.add_paragraph(
        "The Olist Federated Lakehouse project successfully demonstrates the fusion of modern data "
        "engineering practices with cloud-native deployment and AI-driven insights. It stands as a "
        "fully operational blueprint for building resilient, scalable, and intelligent data platforms."
    )

    doc.save('Olist_Project_Documentation_Final.docx')
    print("Final Documentation Word file saved successfully.")

if __name__ == "__main__":
    generate_word()
