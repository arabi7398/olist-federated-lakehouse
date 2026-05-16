from pptx import Presentation
from pptx.util import Inches, Pt
from pptx.enum.text import PP_ALIGN, MSO_AUTO_SIZE
import os

def create_presentation(output_path, template_path):
    if os.path.exists(template_path):
        prs = Presentation(template_path)
        print(f"Using template: {template_path}")
    else:
        prs = Presentation()
        print("Template not found, using default.")

    def apply_text_styling(tf):
        tf.word_wrap = True
        tf.auto_size = MSO_AUTO_SIZE.TEXT_TO_FIT_SHAPE
        for paragraph in tf.paragraphs:
            paragraph.alignment = PP_ALIGN.LEFT
            paragraph.space_before = Pt(6)
            paragraph.space_after = Pt(3)

    def add_slide(title, points, notes=None):
        try:
            slide_layout = prs.slide_layouts[1] # Title + Content
        except IndexError:
            slide_layout = prs.slide_layouts[0]
            
        slide = prs.slides.add_slide(slide_layout)
        
        if slide.shapes.title:
            slide.shapes.title.text = title
        
        content_placeholder = None
        for shape in slide.placeholders:
            if shape.placeholder_format.type == 2: # Body/Content
                content_placeholder = shape
                break
        
        if content_placeholder:
            tf = content_placeholder.text_frame
            tf.clear() # Clear default bullet if template has one
            
            first_p = True
            for p in points:
                if isinstance(p, list): # Sub-points
                    for sub_p in p:
                        p_item = tf.add_paragraph()
                        p_item.text = sub_p
                        p_item.level = 1
                        p_item.space_before = Pt(2)
                else:
                    # Avoid adding empty paragraph at start
                    p_item = tf.paragraphs[0] if first_p else tf.add_paragraph()
                    p_item.text = p
                    p_item.level = 0
                    first_p = False
            
            apply_text_styling(tf)
        
        if notes:
            slide.notes_slide.notes_text_frame.text = notes

    # Slide 1: Title
    title_slide_layout = prs.slide_layouts[0]
    slide = prs.slides.add_slide(title_slide_layout)
    
    if slide.shapes.title:
        slide.shapes.title.text = "Olist Brazilian E-Commerce"
    
    for shape in slide.placeholders:
        if shape.placeholder_format.type == 3: # Subtitle
            tf = shape.text_frame
            tf.text = "Federated Lakehouse & AI Modernization\nDEPI Final Project Portfolio\nArchitecture & Implementation"
            apply_text_styling(tf)
            for p in tf.paragraphs:
                p.alignment = PP_ALIGN.CENTER # Center title subtitle

    # Slide 2: The Challenge
    add_slide("The Business & Technical Challenge", [
        "Data Fragmentation (Silos):",
        ["SQL Server (Transactional) vs MongoDB (Reviews)"],
        "ETL Bottlenecks:",
        ["High latency batch workflows causing reporting delays"],
        "Strategic Goal:",
        ["Unified Federated Lakehouse with sub-second insights"]
    ])

    # Slide 3: Component Deep-Dive
    add_slide("Component Role & Design Evolution", [
        "Kafka (KRaft): Central event bus; shifted from manual production to Debezium CDC.",
        "Spark: Processing engine; enhanced with Watermarking and Iceberg sink support.",
        "Trino: Query Gateway; enabled federation across 5 disparate data sources.",
        "ClickHouse: Real-time storage; optimized Gold Layer for sub-second KPI retrieval."
    ])

    # Slide 4: Architecture Comparison (V1 vs V2)
    add_slide("V1 Core Pipeline vs V2 Federated Lakehouse", [
        "V1 Design (The Foundation):",
        ["Kafka Producer -> Spark -> Postgres Warehouse (Siloed)"],
        "V2 Design (The Evolution):",
        ["Debezium CDC -> Iceberg Lakehouse -> ClickHouse -> Trino (Federated)"],
        "Key Advantage:",
        ["Transition from eventual consistency to full ACID transaction support."]
    ])

    # Slide 5: Observability & Monitoring
    add_slide("Full-Stack Observability (LGTM)", [
        "Loki: Distributed logging for 26+ microservices.",
        "Grafana: Unified Command Center dashboard (olist-overview).",
        "Tempo: Distributed tracing for bottleneck identification.",
        "Prometheus: Core metrics and proactive alerting for pipeline health."
    ])

    # Slide 6: Cloud & GitOps Modernization
    add_slide("Cloud Infrastructure Strategy", [
        "Terraform: Automated Azure AKS provisioning (IaC).",
        "Helm: Modular service management and deployment (Charts).",
        "ArgoCD: GitOps synchronization (GitHub to AKS auto-sync).",
        "Cost Control: Azure B-Series nodes with automated shutdown policies."
    ])

    # Slide 7: AI & Machine Learning Layer
    add_slide("AI Integration: Native Host Inference", [
        "Vulkan Acceleration: Host-native Llama.cpp for maximum GPU performance.",
        "Model: Qwen2.5-Coder-3B optimized for coding and data assistance.",
        "FastAPI Gateway: Lightweight proxy bridging containers and host AI layer.",
        "Outcome: Intelligent sentiment analysis and demand forecasting."
    ])

    # Slide 8: Reliability & Hardening
    add_slide("Technical Stabilization & Security", [
        "Staggered Startup: Layered boot sequence for 26+ containers.",
        "Resource Isolation: 15GB RAM hard-ceiling for stable host operation.",
        "Data Durability: Kafka 'earliest' offset strategy for 0% data loss.",
        "Hardening: SASL Authentication and RBAC implementation."
    ])

    # Slide 9: Project Results & KPIs
    add_slide("Results & Impact Summary", [
        "Scale: 600,000+ analytical records processed and indexed.",
        "Quality: 100% pass rate on 13 dbt transformation models.",
        "Performance: Federated analytical queries reduced to sub-second range.",
        "Status: 100% verified 'Green' baseline across the full stack."
    ])

    # Slide 10: Final Conclusion
    add_slide("Conclusion & Future Roadmap", [
        "Achievement: Successfully deployed a high-maturity Federated Lakehouse.",
        "Future Roadmap:",
        ["Real-time anomaly detection", "Multi-region Azure failover", "Flink Streaming"],
        "Thank You!",
        ["Open for Questions and Discussion"]
    ])

    prs.save(output_path)
    print(f"Refined Presentation with DEPI Template saved to {output_path}")

if __name__ == "__main__":
    template = "DEPI Final Project. PPT Template.pptx"
    create_presentation("Olist_Project_DEPI_Final_Refined.pptx", template)
