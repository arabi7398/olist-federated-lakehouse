# Can you control Microsoft Fabric with Terraform?

The short answer is: **Yes, but it's complicated and much less "complete" than standard Azure services.**

If your goal for the judge is to show a **100% Automated Infrastructure-as-Code** pipeline, here is how Fabric compares to the PaaS route:

## 1. What Terraform CAN do in Fabric
Using the standard `azurerm` provider, you can provision the **Infrastructure Layer**:
- **Fabric Capacity (F-SKU)**: You can create the actual compute capacity that you pay for.
- **Role Assignments**: You can assign permissions to your user account to access that capacity.

## 2. What Terraform STRUGGLES with in Fabric
Fabric is a **SaaS** (Software as a Service) platform, similar to Power BI. Managing the "Inside" of Fabric is where it gets difficult:
- **Workspaces**: There is a new `microsoft/fabric` Terraform provider (in preview), but it is not as stable as the core Azure provider.
- **Lakehouses & Notebooks**: Automating the creation of a Lakehouse, uploading your specific Spark code, and configuring the OneLake shortcuts is significantly harder via Terraform than just deploying a container to AKS.
- **Manual UI steps**: You will likely end up doing 30-40% of the work in the web browser UI, which might make your "Infrastructure as Code" demo look less impressive to a judge who wants to see a single `terraform apply` command.

## 3. Comparison for Phase 7 Execution

| Automation Feature | Option A: Managed PaaS (PostgreSQL/AKS) | Option B: Microsoft Fabric |
|---|---|---|
| **Terraform Maturity** | **High** (Standard `azurerm` provider) | **Low** (Requires experimental providers) |
| **"One-Click" Deploy** | **Yes** (Everything from DB to K8s) | **No** (Likely requires UI work for notebooks) |
| **Code Portability** | **High** (Same Spark code as local) | **Low** (Must port code to Fabric Notebooks) |
| **Judge Impression** | "Excellent DevOps/SRE skills" | "Advanced Modern Data Stack skills" |
