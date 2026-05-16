from fpdf import FPDF

class PDF(FPDF):
    def header(self):
        self.set_font('Arial', 'B', 15)
        self.cell(0, 10, 'Olist Federated Lakehouse & AI Modernization', 0, 1, 'C')
        self.ln(5)

    def footer(self):
        self.set_y(-15)
        self.set_font('Arial', 'I', 8)
        self.cell(0, 10, f'Page {self.page_no()}', 0, 0, 'C')

    def chapter_title(self, title):
        self.set_font('Arial', 'B', 12)
        self.set_fill_color(200, 220, 255)
        self.cell(0, 6, title, 0, 1, 'L', 1)
        self.ln(4)

    def chapter_body(self, body):
        self.set_font('Arial', '', 10)
        self.multi_cell(0, 5, body)
        self.ln()

def generate_pdf():
    pdf = PDF()
    pdf.add_page()

    # Introduction
    pdf.chapter_title('1. Project Overview')
    pdf.chapter_body(
        "The Olist Federated Lakehouse is a production-grade data engineering project designed to unify "
        "fragmented e-commerce data from multiple sources (SQL Server, MongoDB) into a high-performance "
        "analytical ecosystem. The project leverages modern streaming, lakehouse, and AI technologies "
        "to deliver sub-second analytical insights and intelligent predictions."
    )

    # Architecture
    pdf.chapter_title('2. System Architecture')
    pdf.chapter_body(
        "- Ingestion Layer: Kafka KRaft & Schema Registry (Avro/JSON)\n"
        "- Processing Layer: PySpark Structured Streaming with Watermarking\n"
        "- Storage Layer: PostgreSQL (Star Schema), MinIO (Parquet), ClickHouse (MVs), and Apache Iceberg (ACID)\n"
        "- Federation Layer: Trino Gateway for cross-source SQL queries\n"
        "- Observability: LGTM Stack (Loki, Grafana, Tempo, Mimir)\n"
        "- AI Layer: Native Llama.cpp with Vulkan hardware acceleration"
    )

    # Ingestion & Processing
    pdf.chapter_title('3. Data Ingestion & Processing')
    pdf.chapter_body(
        "The pipeline ingests order data in real-time from Kafka. PySpark performs stream-static joins "
        "with SQL Server customer data, validates records against Great Expectations rules, and routes "
        "malformed data to a Dead-Letter Queue (DLQ). Valid data is concurrently upserted into "
        "PostgreSQL and appended to partitioned Parquet files in MinIO."
    )

    # Federated Lakehouse
    pdf.chapter_title('4. Federated Lakehouse & Analytics')
    pdf.chapter_body(
        "By integrating Trino and ClickHouse, the platform enables sub-second reporting on real-time "
        "KPIs. Trino allows users to query data across PostgreSQL, ClickHouse, and Iceberg without "
        "moving data, achieving a true 'Zero-ETL' experience. ClickHouse Materialized Views provide "
        "instant aggregations for the Graduation Portal dashboard."
    )

    # Cloud & GitOps
    pdf.chapter_title('5. Cloud Modernization (Azure)')
    pdf.chapter_body(
        "The infrastructure is managed as code using Terraform and deployed to Azure Kubernetes Service (AKS). "
        "Helm charts are used for modular deployment, while ArgoCD ensures GitOps synchronization. "
        "Cost control is maintained through Standard_B4ms node sizing and auto-shutdown schedules."
    )

    # AI Layer
    pdf.chapter_title('6. AI & Machine Learning Integration')
    pdf.chapter_body(
        "A native Llama.cpp server runs on the host to provide hardware-accelerated LLM inference (Qwen2.5-Coder-3B). "
        "The containerized Prediction API proxies requests to the host, enabling sentiment analysis "
        "on reviews and demand forecasting on historical order data."
    )

    # Results
    pdf.chapter_title('7. Performance & Results')
    pdf.chapter_body(
        "- Scale: Successfully processed and indexed 600,000+ analytical records.\n"
        "- Latency: Achieved sub-second response times for federated analytical queries.\n"
        "- Quality: 100% pass rate on 13/13 dbt transformation tests.\n"
        "- Stability: Hardened sequential startup sequence for high-resource container stacks."
    )

    # Conclusion
    pdf.chapter_title('8. Conclusion')
    pdf.chapter_body(
        "The project successfully demonstrates the implementation of a modern, federated data platform "
        "capable of operating at scale in both local and cloud environments. It serves as a comprehensive "
        "foundation for enterprise-grade data science and analytical workloads."
    )

    pdf.output('Olist_Project_Documentation.pdf')
    print("Documentation PDF saved successfully.")

if __name__ == "__main__":
    generate_pdf()
