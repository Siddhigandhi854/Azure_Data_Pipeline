# Dataset Recommendation: AdventureWorks DW (Enterprise Retail & Sales)

For an enterprise-grade Azure Data Pipeline portfolio project, the **AdventureWorks Data Warehouse (AdventureWorksDW)** is the industry standard. It models a multinational manufacturing and retail company (Adventure Works Cycles) and contains rich transactional, customer, employee, and product relationship layers.

---

## 1. Dataset Download Sources

*   **Clean Exported CSVs with Headers (Recommended)**: [Kaggle AdventureWorks CSVs](https://www.kaggle.com/datasets/snehilgupta/adventure-works-2022-csvs)
*   **Official Microsoft Source**: [Microsoft SQL Server Samples GitHub Repository](https://github.com/microsoft/sql-server-samples/tree/master/samples/databases/adventure-works/data-warehouse-install-script) (Includes SQL DDL and pipe-delimited raw files).

---

## 2. Dataset Description

The dataset simulates a retail business model containing:
*   **Sales Transactions**: Internet sales (B2C) and Reseller sales (B2B).
*   **Dimensions**: Customers, Products (with categories and subcategories), Geography/Regions, Sales Territories, Employees, and a robust Date dimension.
*   **Metrics**: Quantity, Unit Price, Revenue (SalesAmount), TotalProductCost, Tax, Freight, and calculated Gross Profit.

---

## 3. Core Data Dictionary

### Table: `FactInternetSales` (Transactional Sales Layer)
| Column Name | Data Type | Key Type | Description |
| :--- | :--- | :--- | :--- |
| `SalesOrderNumber` | VARCHAR(20) | Business Key | Unique transaction identifier for an order. |
| `OrderDateKey` | INT | Foreign Key | Link to `DimDate` (Order Date). |
| `CustomerKey` | INT | Foreign Key | Link to `DimCustomer`. |
| `ProductKey` | INT | Foreign Key | Link to `DimProduct`. |
| `SalesTerritoryKey`| INT | Foreign Key | Link to `DimSalesTerritory`. |
| `OrderQuantity` | INT | Measure | Number of units purchased. |
| `UnitPrice` | DECIMAL(18,4) | Measure | List price per unit. |
| `ProductStandardCost`| DECIMAL(18,4)| Measure | Base manufacturing standard cost. |
| `SalesAmount` | DECIMAL(18,4) | Measure | Revenue generated (Qty * Price). |
| `TotalProductCost` | DECIMAL(18,4) | Measure | Cost of goods sold (COGS). |
| `Freight` | DECIMAL(18,4) | Measure | Shipping cost charged to the customer. |

### Table: `DimCustomer` (Customer Dimension)
| Column Name | Data Type | Key Type | Description |
| :--- | :--- | :--- | :--- |
| `CustomerKey` | INT | Primary Key | Surrogate key for Customer. |
| `CustomerAlternateKey`| VARCHAR(15) | Business Key | Customer ID from OLTP source. |
| `FirstName` | VARCHAR(50) | Attribute | Customer's first name. |
| `LastName` | VARCHAR(50) | Attribute | Customer's last name. |
| `EmailAddress` | VARCHAR(50) | Attribute | Customer's email. |
| `YearlyIncome` | DECIMAL(15,2) | Attribute | Customer's yearly income. |
| `Gender` | CHAR(1) | Attribute | Gender (M/F). |

### Table: `DimProduct` (Product Dimension)
| Column Name | Data Type | Key Type | Description |
| :--- | :--- | :--- | :--- |
| `ProductKey` | INT | Primary Key | Surrogate key for Product. |
| `ProductAlternateKey` | VARCHAR(25) | Business Key | SKU or Part Number. |
| `EnglishProductName` | VARCHAR(50) | Attribute | Product name. |
| `StandardCost` | DECIMAL(18,4) | Attribute | Cost to produce/acquire the product. |
| `Color` | VARCHAR(15) | Attribute | Product color. |
| `ListPrice` | DECIMAL(18,4) | Attribute | Manufacturer list price. |

### Table: `DimSalesTerritory` (Regional Geography Dimension)
| Column Name | Data Type | Key Type | Description |
| :--- | :--- | :--- | :--- |
| `SalesTerritoryKey` | INT | Primary Key | Surrogate key for Territory. |
| `SalesTerritoryRegion`| VARCHAR(50) | Attribute | Country region name (e.g., Northwest, Southwest). |
| `SalesTerritoryCountry`| VARCHAR(50) | Attribute | Country (e.g., United States, Canada, Germany). |
| `SalesTerritoryGroup` | VARCHAR(50) | Attribute | Continental region group (e.g., North America, Europe). |

### Table: `DimEmployee` (Internal Organizational Dimension)
| Column Name | Data Type | Key Type | Description |
| :--- | :--- | :--- | :--- |
| `EmployeeKey` | INT | Primary Key | Surrogate key for Employee. |
| `ParentEmployeeKey` | INT | Foreign Key | Self-reference key (Manager ID for org hierarchy). |
| `FirstName` | VARCHAR(50) | Attribute | First name. |
| `LastName` | VARCHAR(50) | Attribute | Last name. |
| `Title` | VARCHAR(50) | Attribute | Corporate job title. |
| `BaseRate` | DECIMAL(18,4) | Attribute | Hourly base rate. |

---

## 4. The Business Problem

Executives at Adventure Works Cycles lack unified insights due to siloed data operations between e-commerce sales, reseller partners, regional sales offices, and employee performance reviews. 

### Key Business Pain Points
1.  **Margin Leakage**: Low visibility on product freight costs vs. net profits.
2.  **Territorial Performance**: Inability to identify underperforming regions quickly.
3.  **Customer Churn**: No cohort analysis tracking customer retention patterns.
4.  **Operational Lag**: Latency in synchronizing daily order transactions with corporate warehouse reports.

**Core Solution**: Implement a highly secure, automated daily delta lakehouse pipeline that aggregates transactions, assesses quality checks, builds a query-optimized star schema, and delivers dynamic dashboards.

---

## 5. Enterprise Azure Architecture Overview

To resolve these problems, we deploy the following service topology:

*   **Ingestion**: **Azure Data Factory** orchestrates scheduled pipelines. File loads use parameterization to download raw CSVs from source endpoints and load them directly into **ADLS Gen2**.
*   **Storage (Medallion Lakehouse)**: **Azure Data Lake Storage Gen2 (ADLS Gen2)** structured into:
    *   `bronze/` - Raw ingestion.
    *   `silver/` - Conformed, cleansed Delta tables.
    *   `gold/` - Dimensional Star Schema in Delta format.
*   **Compute**: **Azure Databricks (PySpark)** handles cleansing, schema enforcement, data transformations (joining categories, calculating metrics), and writing to Delta Lake.
*   **Relational Serving Layer**: **Azure SQL Database (Serverless)** hosts Gold dimensional and fact tables for BI reporting.
*   **Security & Governance**: **Azure Key Vault** resolves secrets, storage connection keys, and database logins. **Azure Active Directory (Entra ID)** manages RBAC.
*   **Observability**: **Azure Monitor** and **Log Analytics** track pipeline completions, failures, and compute performance metrics.

---

## 6. Enterprise ETL Workflow

```text
[Source: CSV Data]
       │
       ▼ (Ingest)
1. ADF Copy Pipeline -> Load to ADLS Gen2 (Bronze Zone)
       │
       ▼ (Cleanse & Validate)
2. Databricks PySpark -> Runs python/data_validation.py (Null checks, duplicate removal)
       │
       ▼ (Structure)
3. Save as Delta format in ADLS Gen2 (Silver Zone)
       │
       ▼ (Model & Aggregate)
4. PySpark joins tables -> Builds Fact & Dim structures (Gold Zone)
       │
       ▼ (Serve)
5. ADF Pipeline -> Executes SQL Stored Procedures to MERGE (SCD Type 1/2) into Azure SQL DB
       │
       ▼ (Visualize)
6. Power BI -> DirectQuery/Import connects to SQL views -> Refreshes Report
```

---

## 7. Expected Power BI Dashboard Blueprint

The analytics layer will consist of a **3-Page Interactive Executive Dashboard**:

### Page 1: Sales & Margin Performance (Executive View)
*   **KPI Cards**: Revenue ($), Net Profit ($), Gross Margin (%), Total Orders, Average Order Value (AOV).
*   **Trend Chart**: Monthly Revenue vs. Target (Line/Bar chart with forecasting).
*   **Geospatial Map**: Regional profitability (bubbles indicating revenue, color indicating profit margin).
*   **Slicers**: Region Group, Calendar Year, Product Category.

### Page 2: Customer Retention & Behavior
*   **Customer Cohort Matrix**: Retention rates by signup month.
*   **Demographic breakdown**: Revenue by yearly income brackets and gender.
*   **Top Customers Table**: Customer Name, Total Orders, Lifetime Value (LTV), Churn Indicator.
*   **Scatter Plot**: Average Order Value vs. Purchase Frequency.

### Page 3: Operations & Employee Efficiency
*   **Employee Sales Quotas**: Actual sales vs. Quota target by sales rep.
*   **Shipping Metrics**: Average delivery delay (days) by shipping carrier, Freight costs as a % of Revenue.
*   **Product Performance Matrix**: Inventory turnover rate, return/cancellation rates by SKU.
