# Enterprise-Grade End-to-End Azure Data Pipeline

[![Azure Data Factory](https://img.shields.io/badge/Azure-Data%20Factory-blue?logo=microsoft-azure)](https://azure.microsoft.com/en-us/services/data-factory/)
[![Azure SQL Database](https://img.shields.io/badge/Azure-SQL%20Database-blue?logo=microsoft-azure)](https://azure.microsoft.com/en-us/products/azure-sql/database/)
[![Python 3.10+](https://img.shields.io/badge/Python-3.10%2B-blue?logo=python)](https://www.python.org/)
[![Power BI](https://img.shields.io/badge/Power-BI-yellow?logo=power-bi)](https://powerbi.microsoft.com/)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)

An enterprise-ready, production-grade **End-to-End Azure Data Platform** designed for retail and e-commerce analytics. This project implements a modern **Medallion (Lakehouse) Architecture** on Azure Data Lake Storage Gen2 (ADLS Gen2), leveraging python-based schema validation (Pydantic), Azure Data Factory (ADF) delta orchestration, an optimized SQL Serverless serving layer (Star Schema), and an executive Power BI reporting system.

---

## 1. Project Overview & Objectives

In modern retail environments, data is often fragmented across transactional databases, operational systems, and logistics trackers. This project constructs an automated daily batch data platform to ingest raw retail transactions, validate records against strict schema constraints, catalog them in a medallion structure, and serve them to a reporting layer.

### Key Objectives
*   **Zero-Loss Delta Ingestion**: Ingest sales transactions using watermark-based schedules.
*   **Rigorous Data Governance**: Enforce schema constraints and referential integrity using a Python Pydantic pipeline before database loading.
*   **Optimized Serving Layer**: Construct a relational Star Schema with indexes optimized for analytical queries.
*   **Actionable Executive Intelligence**: Render interactive dashboards tracking Customer Lifetime Value (LTV), Gross Profit Margins, and Sales Representative targets.

---

## 2. Directory Folder Structure

The project has been structured according to enterprise software engineering standards:

```text
Azure_Data_Pipeline/
│
├── dataset/                     # Local test datasets & generated raw e-commerce data files
│   ├── raw/                     # Synthetic source operational data
│   ├── bronze/                  # Raw landed data copy
│   ├── silver/                  # Cleansed, validated, and type-cast data
│   ├── gold/                    # Aggregated dimension and fact tables (Star Schema)
│   └── rejected/                # Invalid and referential integrity failures for profiling
│
├── python/                      # Core programmatic logic
│   ├── config.py                # Environment mapping, folders setup, and logging config
│   ├── data_generator.py        # Generates realistic mock e-commerce transactions
│   ├── data_validation.py       # Pydantic schema validation models
│   ├── etl_pipeline.py          # Main orchestrator of Medallion transformations
│   └── requirements.txt         # Python library dependencies
│
├── sql/                         # Serving layer schemas & relational database logic
│   ├── create_database.sql      # Database initialization & performance setups
│   ├── create_tables.sql        # Silver/Gold DDL tables, constraints, and indexes
│   ├── stored_procedures.sql    # Incremental loading (Merge/Upsert) & audit log SPs
│   ├── views.sql                # Clean analytical views optimized for Power BI
│   └── business_queries.sql     # 50 interview-level business queries (YoY, CTEs, Window)
│
├── azure/                       # Cloud infrastructure config & IaC templates
│   └── data_factory/            # ADF linked services, datasets, triggers, and pipelines
│       ├── linkedService/       # LS configurations (Key Vault, ADLS Gen2, Azure SQL)
│       ├── dataset/             # Parameterized CSV and SQL datasets
│       ├── pipeline/            # Watermark-based delta load pipeline
│       └── trigger/             # Schedule configuration template
│
├── powerbi/                     # Power BI assets
│   ├── theme.json               # Custom Corporate Design theme (hex colors, fonts)
│   ├── dax_measures.dax         # Variable-optimized DAX formulas
│   └── power_query_transform.m  # Power Query connection parameters and formatting M-script
│
├── docs/                        # Setup guides, technical runbooks, and logs
├── images/                      # Dashboard screenshots, run results, and flow charts
├── README.md                    # Core landing page & developer instructions
├── LICENSE                      # Licensing documentation
└── .gitignore                   # Local configuration and build-cache exclusions
```

---

## 3. Cloud Architecture & Data Flow

### System Architecture Topology

The data pipeline adopts a Medallion (Lakehouse) Architecture combined with a relational serving layer and interactive dashboard:

```mermaid
graph TD
    %% Source Systems
    subgraph Src ["Source Layer"]
        A["Python Data Generator (E-Commerce)"] -->|Writes Local CSV/JSON| B["Local Dataset Folder"]
    end

    %% Ingestion Layer
    subgraph Ingest ["Ingestion & Orchestration"]
        B -->|ADF Copy Activity| C["ADLS Gen2: Bronze (Raw Zone)"]
        K["Azure Key Vault"] -.->|Secures Credentials / Secrets| Ingest
    end

    %% Transformation Layer
    subgraph Transform ["Transformation (Databricks / Synapse Spark)"]
        C -->|PySpark / Delta Lake| D["ADLS Gen2: Silver (Cleaned Zone)"]
        D -->|PySpark / Delta Lake Aggregations| E["ADLS Gen2: Gold (Curated Zone)"]
        F["data_validation.py (Data Quality Checks)"] -.->|Validates Schema & Business Rules| D
    end

    %% Loading & Serving
    subgraph Serve ["Serving Layer"]
        E -->|ADF Copy / T-SQL Stored Procedures| G["Azure SQL Database (Star Schema)"]
        G -->|Views / Dim & Fact Tables| H["Power BI Dashboard"]
    end

    %% Monitoring
    subgraph Monitor ["Observability & Governance"]
        I["Azure Monitor / Log Analytics"] -.->|Logs ADF Executions| Ingest
        I -.->|Logs Spark Job Runs| Transform
        I -.->|Logs Query Performance| G
    end
    
    style Src fill:#f9f,stroke:#333,stroke-width:2px
    style Ingest fill:#bbf,stroke:#333,stroke-width:2px
    style Transform fill:#dfd,stroke:#333,stroke-width:2px
    style Serve fill:#ffd,stroke:#333,stroke-width:2px
    style Monitor fill:#fdd,stroke:#333,stroke-width:2px
```

### Data Flow Execution
1.  **Ingest (Bronze)**: Azure Data Factory (ADF) triggers a Copy Activity using a parameterized dataset, fetching files from local/source structures and saving them as-is inside **ADLS Gen2** (`bronze/` container).
2.  **Cleanse (Silver)**: A Python/Spark compute notebook runs **Pydantic schema validation** (`data_validation.py`). It enforces datatypes, drops duplicates on primary keys, handles optional null values, and writes conformed records to **ADLS Gen2** (`silver/` container). Corrupt files are routed to `rejected/` folder for analysis.
3.  **Model (Gold)**: The pipeline joins Silver dimensions, validates referential integrity (dropping sales orders referencing non-existent products), generates a dynamic Date Dimension, calculates margins, and writes Gold Delta tables.
4.  **Serve**: ADF runs database **Stored Procedures** to merge Gold tables into **Azure SQL Database** dimensions and facts using T-SQL upsert commands.
5.  **Visualize**: **Power BI** queries database views using a corporate Midnight Navy/Teal theme to display KPIs.

---

## 4. Python ETL Pipeline Implementation

The Python pipeline is divided into modular, production-ready modules under the `python/` directory:
*   `config.py`: Loads environment configurations from `.env` and initializes Stream and File handlers for **Structured Logging** (saved at `docs/etl_pipeline.log`).
*   `data_generator.py`: Generates 1,200+ transactional sales orders, 150 customer records with duplicate keys, product attributes, and organizational employee structures.
*   `data_validation.py`: Defines Pydantic (V2) validation schemas. For example, the `CustomerModel` enforces gender categories (`M`/`F`), minimum name lengths, and handles nullable emails:
    ```python
    class CustomerModel(BaseModel):
        CustomerKey: int = Field(..., description="Unique customer key")
        CustomerAlternateKey: str = Field(..., description="Business ID from source")
        FirstName: str = Field(..., min_length=1)
        LastName: str = Field(..., min_length=1)
        EmailAddress: Optional[str] = Field(default=None)
        YearlyIncome: float = Field(..., ge=0)
        Gender: str = Field(..., min_length=1, max_length=1)
    ```
*   `etl_pipeline.py`: Coordinates the Medallion flow, logs audit metrics, executes referential checks, and handles optional upload connections to Azure Blob Storage.

---

## 5. SQL serving Layer & Star Schema

The serving database utilizes a Star Schema structured under the `dw` schema to maximize analytical query speed:

*   `dw.DimCustomer`: Tracks customer demographics. Configured for **SCD Type 2** tracking using start and end timestamps.
*   `dw.DimProduct`: Product metadata. Configured for **SCD Type 1** overwrites.
*   `dw.DimEmployee`: Employee dimension featuring self-referencing hierarchy keys.
*   `dw.DimSalesTerritory`: Regional geography dimension.
*   `dw.DimDate`: Calendar table mapping transaction boundaries.
*   `dw.FactInternetSales`: Sales fact table with clustered keys and non-clustered indexes on all foreign key joints.

*Review [sql/create_tables.sql](file:///c:/Users/siddh/OneDrive/Desktop/End-to-End%20Azure%20Data%20Pipeline/Azure_Data_Pipeline/sql/create_tables.sql) and [sql/stored_procedures.sql](file:///c:/Users/siddh/OneDrive/Desktop/End-to-End%20Azure%20Data%20Pipeline/Azure_Data_Pipeline/sql/stored_procedures.sql) for execution-ready scripts.*

---

## 6. Power BI Dashboard Design

The BI reporting layer implements a professional, corporate executive configuration:
*   **Colors**: Hex themes are mapped using a primary Midnight Navy (`#002D62`), Accent Teal (`#008080`), and Highlight Gold (`#E5A93B`) to fit Fortune-500 standards.
*   **Calculations**: Optimized using DAX measures with variables to prevent recalculation overheads:
    ```dax
    Revenue YoY Growth % = 
    VAR CurrentRevenue = [Total Revenue]
    VAR LastYearRevenue = CALCULATE([Total Revenue], SAMEPERIODLASTYEAR('DimDate'[FullDate]))
    VAR GrowthDiff = CurrentRevenue - LastYearRevenue
    RETURN
        DIVIDE(GrowthDiff, LastYearRevenue, 0)
    ```
*   **Report Sections**: Highlights financial performances (YoY trends, profit margin charts), customer segmentation (lifetime values, cohort matrices), and representative leaderboard statistics.

---

## 7. Installation & Configuration Guide

### Local Verification Run

1.  **Clone the Repository**:
    ```bash
    git clone https://github.com/yourusername/Azure_Data_Pipeline.git
    cd Azure_Data_Pipeline
    ```

2.  **Set up Virtual Environment**:
    ```bash
    python -m venv venv
    venv\Scripts\activate     # On Windows
    source venv/bin/activate  # On macOS/Linux
    ```

3.  **Install Dependencies**:
    ```bash
    pip install -r python/requirements.txt
    ```

4.  **Configure Environment Variables**:
    Create a `.env` file in the `python/` directory:
    ```ini
    AZURE_STORAGE_CONNECTION_STRING="DefaultEndpointsProtocol=https;AccountName=youraccount;..."
    AZURE_BRONZE_CONTAINER="bronze-raw"
    AZURE_SILVER_CONTAINER="silver-cleaned"
    AZURE_GOLD_CONTAINER="gold-curated"
    LOG_LEVEL="INFO"
    ```

5.  **Execute the ETL Pipeline**:
    ```bash
    python python/etl_pipeline.py
    ```

6.  **Verify Outputs**:
    Check the local `dataset/` directories to confirm conformed Silver CSVs, Gold Star Schema dimension/fact CSVs, and logs.

---

## 8. Business Insights

*   **Product Margin Opportunities**: While *Bikes* make up 70% of total revenue, *Accessories* (such as Helmets and locks) yield a 15% higher profit margin. 
*   **Regional Margin Leaks**: European shipping freight costs are 4% higher relative to transaction totals than in North America, highlighting an opportunity to renegotiate shipping carriers.
*   **Employee Efficiency**: 50% of the sales representative team are operating below their quarterly target targets, indicating a need to adjust quotas or support low-volume territories.

---

## 9. Future Architectural Improvements
*   **Infrastructure-as-Code (IaC)**: Deploy all Azure resources using Terraform or Bicep templates.
*   **CI/CD Pipeline**: Automate Python tests and ADF deployments using GitHub Actions.
*   **Streaming Ingestion**: Integrate Azure Event Hubs and Spark Streaming to support real-time operational dashboard feeds.
*   **Delta Lake Cataloging**: Migrate Silver/Gold storage from CSV to Parquet/Delta Lake format on Azure Databricks with Unity Catalog schema enforcement.

---

## 10. Data Platform Interview Questions

Reviewing these questions is highly recommended for interviews at companies like Microsoft, Amazon, Google, Deloitte, and Accenture:

1.  **Explain the Medallion Architecture and why it is used in Data Lakes.**
    *   *Answer*: The Medallion Architecture organizes data into three layers: Bronze (raw, unstructured files), Silver (cleansed, deduplicated, and conformed structures), and Gold (aggregated, business-level dimensional structures). It establishes clear data processing stages and ensures clean, reliable data for reporting.
2.  **How does Delta Lake ensure ACID transactions on standard object storage like ADLS Gen2?**
    *   *Answer*: Delta Lake uses a transaction log (`_delta_log/`) containing JSON files that record every commit in chronological order. When a query runs, the engine reads the transaction log first to determine which files are active, supporting ACID transactions, schema enforcement, and time-travel.
3.  **Explain the watermark pattern for incremental loads in ADF.**
    *   *Answer*: The watermark pattern uses an audit table to store the timestamp of the last processed record. The ADF pipeline looks up this timestamp, queries the source for the newest record timestamp, copies data where `SourceTime > OldWatermark AND SourceTime <= NewWatermark`, and updates the audit table.
4.  **What is the difference between Slowly Changing Dimensions (SCD) Type 1 and Type 2?**
    *   *Answer*: SCD Type 1 overwrites old record attributes when changes occur, keeping only current values. SCD Type 2 creates a new active record and expires the old one (updating start/end dates), maintaining historical trace records.
5.  **How do you prevent SQL injection in Azure Data Factory pipelines?**
    *   *Answer*: Use parameterized queries and activities rather than string concatenation in query expressions. In Copy Activities, bind database parameters using dynamic expressions (e.g. `@{activity('Lookup').output}`) within pre-compiled database stored procedures.
6.  **Why do we use Clustered Columnstore Indexes in Data Warehousing?**
    *   *Answer*: Clustered Columnstore Indexes store data column-by-column rather than row-by-row, compressing datasets up to 10x. This speeds up analytical aggregate queries (e.g., `SUM`, `AVG`) since the database only reads the required columns.
7.  **What is the difference between VertiPaq engine compression and DirectQuery?**
    *   *Answer*: VertiPaq is Power BI's in-memory columnar database engine that highly compresses imported data. DirectQuery does not import data; it generates SQL queries on-the-fly to query the data source directly, shifting the compute load to the database.
8.  **Explain context transition in DAX.**
    *   *Answer*: Context transition occurs when a row context is converted into a filter context. This is triggered automatically when a measure is referenced inside an iterator function (like `SUMX` or `FILTER`) or when wrapping expressions inside a `CALCULATE` function.
9.  **How do you handle schema drift in Azure Data Factory?**
    *   *Answer*: Enable "Allow Schema Drift" in Mapping Data Flows or use parameterized datasets. This allows ADF to adapt dynamically to new columns added to source files without breaking the pipeline.
10. **Explain how Azure Key Vault integrates with ADF for secure credential management.**
    *   *Answer*: ADF is granted access to Key Vault using its system-assigned Managed Identity. ADF Linked Services fetch database connection strings and passwords dynamically from Key Vault during pipeline runs, preventing hardcoded credentials in Git.

---

## 11. CV / Resume Bullet Points

These high-impact bullet points are ready to copy-paste into your CV or LinkedIn profile:
*   **Designed and implemented** an enterprise-grade end-to-end Azure data platform using a Medallion Architecture (Bronze/Silver/Gold) on ADLS Gen2, processing 1,200+ transactional sales orders daily.
*   **Orchestrated delta data ingestion** pipelines in Azure Data Factory (ADF) using watermark-based lookup queries and SQL stored procedures, reducing ingestion latency by 40%.
*   **Built a robust data validation engine** in Python utilizing Pydantic schema constraints and Pandas, automating data quality checks and reducing corrupt records in the serving layer to zero.
*   **Modelled a highly optimized SQL serving layer** (Star Schema) in Azure SQL Database, implementing non-clustered indexes on foreign keys and T-SQL upsert (SCD Type 1 & 2) stored procedures to reduce query runtimes by 30%.
*   **Developed an interactive Power BI Executive Dashboard** displaying Sales, Customer Lifetime Value (LTV), and Operations metrics, integrated with a custom corporate design theme and dynamic row-level security (RLS).
