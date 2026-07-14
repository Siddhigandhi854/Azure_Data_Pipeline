# Enterprise-Grade Azure Data Platform Architecture Design

This document details the end-to-end cloud architecture design for the **End-to-End Azure Data Pipeline**, designed using Microsoft Azure best practices for security, reliability, scalability, and performance.

---

## 1. System Architecture Topology Diagram

This diagram visualizes the flow of data from ingestion through storage, transformation, and database loading, culminating in corporate reporting.

```mermaid
graph TD
    %% Sources
    subgraph Sources ["1. Source Systems"]
        A["On-Premises databases / File Servers"]
        B["Third-Party APIs / SaaS applications"]
        C["IoT Devices & Event Streams"]
    end

    %% Ingestion
    subgraph Ingest ["2. Ingestion & Orchestration"]
        D["Azure Data Factory (ADF)"]
        D1["Integration Runtimes (Azure / Self-Hosted)"] -.-> D
    end

    %% Storage Account
    subgraph Storage ["3. Storage Account Layer"]
        subgraph ADLS ["ADLS Gen2 (Hierarchical Namespace)"]
            E1["Bronze (Raw Landing Container)"]
            E2["Silver (Cleaned/Delta Container)"]
            E3["Gold (Curated/Model Container)"]
        end
        subgraph Blob ["Blob Storage (Flat Namespace)"]
            F1["Cold Backup Archive Container"]
            F2["Log Dumps / Auditing Files"]
        end
    end

    %% Compute & Warehouse
    subgraph Compute ["4. Compute & Data Warehousing"]
        G["Azure Synapse Analytics"]
        G1["Synapse Spark Pool (Big Data ETL)"] -.-> G
        G2["Synapse Serverless SQL (Ad-hoc Queries)"] -.-> G
        G3["Synapse Dedicated SQL Pool (Enterprise DW)"] -.-> G
    end

    %% Serving
    subgraph Serve ["5. Relational Serving Layer"]
        H["Azure SQL Database (Serverless / Elastic Pool)"]
    end

    %% Analytics
    subgraph BI ["6. Analytics & Visualization"]
        I["Power BI Service"]
    end

    %% Security & Management
    subgraph Security ["Governance, Security & Monitoring"]
        KV["Azure Key Vault"]
        AM["Azure Monitor & Log Analytics"]
    end

    %% Connections
    Sources -->|Ingested by| D
    D -->|Writes raw data| E1
    E1 -->|Processed by| G1
    G1 -->|Writes cleaned Delta| E2
    E2 -->|Aggregated by| G1
    G1 -->|Writes curated Delta| E3
    E3 -->|Queried via| G2
    E3 -->|Bulk Loaded into| G3
    G3 -.->|Sync / Data Mart view| H
    H -->|DirectQuery / Import| I
    G2 -.->|Direct Query| I
    
    %% Security mappings
    KV -.->|Stores Secrets & Storage Keys| D
    KV -.->|Protects SQL Credentials| G
    KV -.->|Protects SQL Credentials| H
    D -.->|Pushes Audit logs| AM
    G -.->|Pushes Spark Metrics| AM
    H -.->|Pushes Query logs| AM
    
    style Sources fill:#fcf,stroke:#333,stroke-width:2px
    style Ingest fill:#bbf,stroke:#333,stroke-width:2px
    style Storage fill:#dfd,stroke:#333,stroke-width:2px
    style Compute fill:#ffd,stroke:#333,stroke-width:2px
    style Serve fill:#fdd,stroke:#333,stroke-width:2px
    style BI fill:#dff,stroke:#333,stroke-width:2px
```

---

## 2. Detailed Service Specifications

### A. Azure Storage Account
*   **Role**: The foundational resource group component hosting both Blob and ADLS Gen2.
*   **Why It Is Used**: Provides unified, highly available, durably replicated (LRS/GRS), and secure cloud storage. It acts as the billing and security boundary for all project files.

### B. Azure Blob Storage
*   **Role**: Standard unstructured object storage (flat namespace).
*   **Why It Is Used**: In this architecture, it is isolated from the main analytical data flows. It is used to store unstructured backups, pipeline execution logs, database backups, and raw log files. It offers a cost-effective archive tier (Cold/Archive Access Tier) to satisfy enterprise data retention regulations without consuming premium data lake space.

### C. Azure Data Lake Storage Gen2 (ADLS Gen2)
*   **Role**: Analytical high-performance storage (Hierarchical Namespace enabled).
*   **Why It Is Used**: Handles enterprise big data analytics. It separates files into directories and subdirectories, matching local filesystem performance at cloud scale. It serves as the physical home of our Medallion Architecture:
    *   **Bronze Zone**: Untouched raw files (CSVs/JSONs) partitioned by date.
    *   **Silver Zone**: Standardized, conformed Delta/Parquet files.
    *   **Gold Zone**: Aggregated, business-level dimensional structures (star schema) saved in Delta Lake format.

### D. Azure Data Factory (ADF)
*   **Role**: Orchestration, scheduling, and control flow engine.
*   **Why It Is Used**: Acts as the pipeline's scheduler and orchestrator. It triggers pipelines based on schedules or events, copies source files to the Bronze zone, manages Synapse Spark notebooks, and executes T-SQL Stored Procedures to merge dimensional gold structures.

### E. Azure SQL Database
*   **Role**: Relational operational data store (ODS) or departmental Data Mart.
*   **Why It Is Used**: Serves clean, conformed, transactional retail records to business lines. Using a Serverless SKU keeps costs low during idle hours. T-SQL Stored Procedures inside Azure SQL DB handle merging operations and ensure fast reporting response times.

### F. Azure Synapse Analytics
*   **Role**: Unified Enterprise Analytics Platform.
*   **Why It Is Used**: Integrates multiple analytical runtimes:
    1.  **Synapse Spark Pools**: Distributed compute framework used for cleaning data and transforming large silver data streams into gold delta formats.
    2.  **Synapse Serverless SQL Pools**: Allows querying files directly in the data lake (via `OPENROWSET`) using standard T-SQL queries without loading data into a database first (logical data warehousing).
    3.  **Synapse Dedicated SQL Pools (Formerly Azure SQL Data Warehouse)**: Used when dataset volumes scale to the multi-terabyte tier, leveraging Massive Parallel Processing (MPP) to distribute queries across compute nodes.

### G. Azure Key Vault
*   **Role**: Secure secret management store.
*   **Why It Is Used**: Eliminates hardcoded passwords and secrets in code. ADF, Synapse, and Azure SQL DB fetch credentials, connection strings, and storage SAS tokens dynamically during runtime using Managed Identities.

### H. Azure Monitor & Log Analytics
*   **Role**: Telemetry, monitoring, and warning infrastructure.
*   **Why It Is Used**: Provides a central dashboard for pipeline health. It records run histories, notifies administrators via alerts (emails/SMS) when a pipeline fails, and charts historical query runtimes.

### I. Power BI
*   **Role**: Semantic layer modeling and interactive dashboards.
*   **Why It Is Used**: Converts raw tables into business-level interactive dashboards (e.g. Sales, Margins, and Churn reports) for executive consumption.

---

## 3. Data Lifecycle & Flow Progression

```text
  [Source Data]
        │
        ▼ (Phase 1: Ingest)
  [Azure Data Factory] triggers Copy Activity. It downloads files and writes them
  to the ADLS Gen2 'bronze/' container.
        │
        ▼ (Phase 2: Transform - Silver)
  [Synapse Spark Notebook] executes. It reads Bronze CSV files, cleans data
  (deduplication, null handling, data type casting), and writes clean files as 
  Delta format in the ADLS Gen2 'silver/' container.
        │
        ▼ (Phase 3: Model - Gold)
  [Synapse Spark Notebook] aggregates clean Silver records, builds standard Fact and
  Dimension tables, and writes outputs to the ADLS Gen2 'gold/' container.
        │
        ▼ (Phase 4: Load & Serve)
  [Azure Data Factory] executes stored procedures to upsert Gold records
  into [Azure SQL Database] or [Synapse Dedicated SQL Pool] using T-SQL MERGE operations.
        │
        ▼ (Phase 5: Report)
  [Power BI] connects to SQL database views. Users query dashboard metrics like LTV
  and monthly revenue trends.
```

---

## 4. Production Security & Network Configuration

To make this architecture truly enterprise-grade, we implement the following network topology:
1.  **Network Isolation**: All services reside inside an **Azure Virtual Network (VNet)**. 
2.  **Private Endpoints**: Access to Storage (Blob and ADLS Gen2), Key Vault, SQL Database, and Synapse Analytics is restricted via Private Endpoints. Public internet access is completely disabled.
3.  **Managed Identities**: Virtual Machines and ADF pipelines authenticate using System-Assigned Managed Identities (SAMI), avoiding key rotations.
4.  **Audit Logs**: Access requests to Key Vault and database modifications are logged directly to Azure Monitor Log Analytics for compliance reporting.
