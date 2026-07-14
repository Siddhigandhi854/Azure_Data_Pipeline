# Azure Data Factory Setup & Pipeline Configuration Guide

This guide explains the key components and configurations of the **Azure Data Factory (ADF)** pipeline created in the `azure/data_factory/` folder. It is designed to help beginners understand how Linked Services, Datasets, Pipelines, Parameterizations, and Triggers work in an enterprise project.

---

## 1. Linked Services (The "Connection Strings")

Linked Services act like database connection strings in software development. They define the connection credentials, server URLs, and authentication methods.

*   **[LS_AzureKeyVault.json](file:///c:/Users/siddh/OneDrive/Desktop/End-to-End%20Azure%20Data%20Pipeline/Azure_Data_Pipeline/azure/data_factory/linkedService/LS_AzureKeyVault.json)**:
    *   *What it does*: Establishes a secure connection to Azure Key Vault using the factory's Managed Identity.
    *   *Why we do this*: Rather than typing passwords or access keys directly into ADF pipelines, we store them in Key Vault. ADF uses this connection to fetch secrets dynamically when running.
*   **[LS_AdlsGen2.json](file:///c:/Users/siddh/OneDrive/Desktop/End-to-End%20Azure%20Data%20Pipeline/Azure_Data_Pipeline/azure/data_factory/linkedService/LS_AdlsGen2.json)**:
    *   *What it does*: Connects ADF to Azure Data Lake Storage Gen2.
    *   *Why we do this*: This is our file storage container where raw files land. ADF uses this connection to read raw CSV files and write transformed Parquet/Delta tables.
*   **[LS_AzureSqlDatabase.json](file:///c:/Users/siddh/OneDrive/Desktop/End-to-End%20Azure%20Data%20Pipeline/Azure_Data_Pipeline/azure/data_factory/linkedService/LS_AzureSqlDatabase.json)**:
    *   *What it does*: Connects to our relational database.
    *   *Why we do this*: This is the serving layer database. The linked service retrieves the database password dynamically from `LS_AzureKeyVault` (under the name `sql-admin-password`), keeping the architecture secure.

---

## 2. Parameterized Datasets (The "Dynamic References")

Datasets are pointers to specific tables or files inside our Linked Services. Instead of creating 50 different datasets for 50 different tables, we create a few **parameterized** datasets that can point to anything on-the-fly.

*   **[DS_AdlsGen2_Csv.json](file:///c:/Users/siddh/OneDrive/Desktop/End-to-End%20Azure%20Data%20Pipeline/Azure_Data_Pipeline/azure/data_factory/dataset/DS_AdlsGen2_Csv.json)**:
    *   *What it does*: Points to a CSV file in ADLS Gen2.
    *   *Parameterization*: It accepts three inputs: `Container`, `Directory`, and `FileName`. If we want to read `sales.csv` from the `bronze` container, we pass those values into the dataset parameters instead of creating a new dataset.
*   **[DS_AzureSqlTable.json](file:///c:/Users/siddh/OneDrive/Desktop/End-to-End%20Azure%20Data%20Pipeline/Azure_Data_Pipeline/azure/data_factory/dataset/DS_AzureSqlTable.json)**:
    *   *What it does*: Points to a table in the SQL Database.
    *   *Parameterization*: It accepts two inputs: `SchemaName` and `TableName`. This lets us point to `staging.StgSalesSource` or `dw.FactInternetSales` using a single dataset object.

---

## 3. The Orchestration Pipeline

The Pipeline is where the actual ETL workflow logic is designed. It contains activities connected in sequence.

*   **[PL_Incremental_Load_Sales.json](file:///c:/Users/siddh/OneDrive/Desktop/End-to-End%20Azure%20Data%20Pipeline/Azure_Data_Pipeline/azure/data_factory/pipeline/PL_Incremental_Load_Sales.json)**:
    *   **Lookup Activities (`GetOldWatermark` & `GetNewWatermark`)**: 
        *   `GetOldWatermark` queries the audit table `audit.WatermarkTable` to find when the last successful sales record was imported.
        *   `GetNewWatermark` checks the source system to find the newest `LastModifiedDate` timestamp.
    *   **Copy Activity (`DeltaCopySales`)**:
        *   Reads from the source, filtering for records modified *between* the Old Watermark and the New Watermark.
        *   Sinks the output directly to the SQL Database, executing the merge stored procedure `dw.sp_MergeFactInternetSales` to upsert/insert the new data.
    *   **Stored Procedure Activity (`UpdateWatermarkValue`)**:
        *   Runs on success of the Copy Activity, writing the new timestamp back to `audit.WatermarkTable` so the next pipeline run knows where to start.
    *   **Web Activity (`SendFailureAlert`)**:
        *   Acts as our **Error Handling Gateway**. If the copy fails, it triggers a POST call to a Webhook URL (like an Azure Logic App) to send email alerts to the team.

---

## 4. Pipeline Trigger Scheduling

*   **[TR_Daily_Schedule.json](file:///c:/Users/siddh/OneDrive/Desktop/End-to-End%20Azure%20Data%20Pipeline/Azure_Data_Pipeline/azure/data_factory/trigger/TR_Daily_Schedule.json)**:
    *   *What it does*: Automates the pipeline.
    *   *Configuration*: Configured as a daily schedule trigger that wakes up the pipeline at exactly 02:00 AM UTC every day.

---

## 5. Monitoring & Performance Log Analytics

*   ADF runs send logs to Azure Monitor.
*   Data Engineers can query pipeline telemetry using **Kusto Query Language (KQL)**. For example, to find failed runs:
    ```kusto
    ADFActivityRun
    | where Status == "Failed"
    | project TimeGenerated, PipelineName, ActivityName, ErrorMessage
    ```
