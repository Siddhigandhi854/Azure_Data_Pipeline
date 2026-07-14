import os
import shutil
from pathlib import Path
import pandas as pd
from azure.storage.blob import BlobServiceClient
import config
from data_validation import DataValidator

logger = config.get_logger("etl_pipeline")

# Ensure rejected directory exists for logging data quality issues
REJECTED_DIR = config.DATASET_DIR / "rejected"
REJECTED_DIR.mkdir(exist_ok=True)

def initialize_source_data():
    """Triggers mock data generation if raw source files do not exist."""
    import data_generator
    
    raw_files = ["customers.csv", "products.csv", "employees.csv", "territories.csv", "sales.csv"]
    missing = [f for f in raw_files if not (config.RAW_DATA_DIR / f).exists()]
    
    if missing:
        logger.info(f"Missing source files: {missing}. Executing synthetic data generator...")
        data_generator.main()
    else:
        logger.info("Raw source datasets found in workspace. Proceeding to ingestion.")

# --- 1. Bronze Ingestion Layer (Raw Zone) ---
def ingest_to_bronze():
    """
    Simulates ADF Copy pipeline locally.
    Copies raw files exactly as-is to the Bronze landing container directory.
    """
    logger.info("Executing Ingestion: Raw Source -> Bronze Zone")
    for file_path in config.RAW_DATA_DIR.glob("*.csv"):
        dest_path = config.BRONZE_DATA_DIR / file_path.name
        shutil.copy2(file_path, dest_path)
        logger.info(f"Ingested raw file to Bronze: {dest_path}")

# --- 2. Silver Transformation Layer (Cleaned & Conformed Zone) ---
def run_silver_processing() -> dict:
    """
    Executes schema validations, deduplication, missing value handling,
    and type normalization. Outputs clean tables to Silver folder.
    """
    logger.info("Executing Transformation: Bronze Zone -> Silver Zone")
    
    silver_dfs = {}
    
    # Load Bronze datasets
    customers_raw = pd.read_csv(config.BRONZE_DATA_DIR / "customers.csv")
    products_raw = pd.read_csv(config.BRONZE_DATA_DIR / "products.csv")
    employees_raw = pd.read_csv(config.BRONZE_DATA_DIR / "employees.csv")
    sales_raw = pd.read_csv(config.BRONZE_DATA_DIR / "sales.csv")

    datasets = {
        "customers": (customers_raw, "CustomerKey"),
        "products": (products_raw, "ProductKey"),
        "employees": (employees_raw, "EmployeeKey"),
        "sales": (sales_raw, "SalesOrderNumber")
    }

    for name, (df, primary_key) in datasets.items():
        logger.info(f"Processing Silver transformations for dataset: {name}")
        
        # A. Schema and Data Constraint Validation
        valid_df, rejected_df = DataValidator.validate_dataframe(df, name)
        
        # Write rejected records to a quality log path
        if not rejected_df.empty:
            rejected_file = REJECTED_DIR / f"{name}_rejected.csv"
            rejected_df.to_csv(rejected_file, index=False)
            logger.warning(f"Exported {len(rejected_df)} corrupted records to: {rejected_file}")

        if valid_df.empty:
            logger.error(f"Dataset '{name}' has no valid rows after validation. Terminating stage.")
            continue

        # B. Deduplication on Primary Keys
        initial_count = len(valid_df)
        valid_df = valid_df.drop_duplicates(subset=[primary_key], keep="first")
        dedup_count = len(valid_df)
        if initial_count != dedup_count:
            logger.info(f"Removed {initial_count - dedup_count} duplicate rows from '{name}'")

        # C. Missing Value Imputation
        if name == "customers" and "EmailAddress" in valid_df.columns:
            valid_df["EmailAddress"] = valid_df["EmailAddress"].fillna("Not Provided")
            
        if name == "employees" and "ParentEmployeeKey" in valid_df.columns:
            valid_df["ParentEmployeeKey"] = valid_df["ParentEmployeeKey"].fillna(-1).astype(int)

        # D. Save to Silver Zone
        silver_file = config.SILVER_DATA_DIR / f"{name}.csv"
        valid_df.to_csv(silver_file, index=False)
        logger.info(f"Cleaned silver dataset exported to: {silver_file}")
        
        silver_dfs[name] = valid_df

    # Load Territories (static reference metadata, just copy as clean silver)
    territories_df = pd.read_csv(config.BRONZE_DATA_DIR / "territories.csv")
    territories_df.to_csv(config.SILVER_DATA_DIR / "territories.csv", index=False)
    silver_dfs["territories"] = territories_df

    return silver_dfs

# --- 3. Gold Dimensional Layer (Curated serving schema) ---
def run_gold_processing(silver_dfs: dict):
    """
    Constructs fact tables, dimensional lookups, and calculated margins.
    Executes referential checks and builds dynamic Date Dimensions.
    """
    logger.info("Executing Modeling: Silver Zone -> Gold Zone")
    
    customers = silver_dfs.get("customers")
    products = silver_dfs.get("products")
    employees = silver_dfs.get("employees")
    sales = silver_dfs.get("sales")
    territories = silver_dfs.get("territories")

    # A. Referential Integrity Checks
    logger.info("Verifying Referential Integrity constraints...")
    
    valid_products_keys = set(products["ProductKey"])
    valid_customer_keys = set(customers["CustomerKey"])
    valid_territory_keys = set(territories["SalesTerritoryKey"])
    valid_employee_keys = set(employees["EmployeeKey"])

    # Boolean mask check
    referential_mask = (
        sales["ProductKey"].isin(valid_products_keys) &
        sales["CustomerKey"].isin(valid_customer_keys) &
        sales["SalesTerritoryKey"].isin(valid_territory_keys) &
        sales["EmployeeKey"].isin(valid_employee_keys)
    )
    
    clean_sales = sales[referential_mask].copy()
    orphaned_sales = sales[~referential_mask].copy()

    if not orphaned_sales.empty:
        orphaned_file = REJECTED_DIR / "sales_referential_failures.csv"
        orphaned_sales.to_csv(orphaned_file, index=False)
        logger.warning(
            f"Referential integrity failure: Removed {len(orphaned_sales)} orders. Logged at: {orphaned_file}"
        )

    # B. Gold Transformations: Dimensions Mapping
    logger.info("Writing Gold Dimensions...")
    
    # Customer Dimension
    dim_customer = customers.rename(columns={"CustomerAlternateKey": "CustomerAlternateID"})
    dim_customer.to_csv(config.GOLD_DATA_DIR / "dim_customer.csv", index=False)
    
    # Product Dimension
    dim_product = products.copy()
    dim_product.to_csv(config.GOLD_DATA_DIR / "dim_product.csv", index=False)

    # Employee Dimension (Construct full name)
    dim_employee = employees.copy()
    dim_employee["EmployeeFullName"] = dim_employee["FirstName"] + " " + dim_employee["LastName"]
    dim_employee.to_csv(config.GOLD_DATA_DIR / "dim_employee.csv", index=False)

    # Territory Dimension
    dim_territory = territories.copy()
    dim_territory.to_csv(config.GOLD_DATA_DIR / "dim_territory.csv", index=False)

    # C. Gold Transformations: Dynamic Date Dimension Generator
    logger.info("Generating Date Dimension from sales activities...")
    all_dates = pd.concat([clean_sales["OrderDate"], clean_sales["ShipDate"]]).dropna().unique()
    date_series = pd.to_datetime(all_dates)
    
    dim_date = pd.DataFrame({
        "DateKey": date_series.strftime("%Y%m%d").astype(int),
        "FullDate": date_series.strftime("%Y-%m-%d"),
        "DayOfWeekNumber": date_series.dayofweek + 1,
        "DayOfWeekName": date_series.strftime("%A"),
        "DayOfMonth": date_series.day,
        "DayOfYear": date_series.dayofyear,
        "WeekOfYear": date_series.isocalendar().week.astype(int),
        "MonthName": date_series.strftime("%B"),
        "MonthNumber": date_series.month,
        "Quarter": date_series.quarter,
        "Year": date_series.year
    })
    dim_date = dim_date.sort_values(by="DateKey").reset_index(drop=True)
    dim_date.to_csv(config.GOLD_DATA_DIR / "dim_date.csv", index=False)

    # D. Gold Transformations: Fact Table Construction (Business metrics)
    logger.info("Constructing Fact Internet Sales table...")
    
    fact_sales = clean_sales.copy()
    
    # Convert dates to foreign keys
    fact_sales["OrderDateKey"] = pd.to_datetime(fact_sales["OrderDate"]).dt.strftime("%Y%m%d").astype(int)
    fact_sales["ShipDateKey"] = pd.to_datetime(fact_sales["ShipDate"]).dt.strftime("%Y%m%d").astype(int)
    
    # Derive Financial Measures
    # GrossProfit = SalesAmount - TotalProductCost - DiscountAmount
    fact_sales["GrossProfit"] = round(
        fact_sales["SalesAmount"] - fact_sales["TotalProductCost"] - fact_sales["DiscountAmount"], 2
    )
    # UnitProfit = UnitPrice - (TotalProductCost / OrderQuantity)
    fact_sales["UnitProfit"] = round(
        fact_sales["UnitPrice"] - (fact_sales["TotalProductCost"] / fact_sales["OrderQuantity"]), 2
    )

    # Drop raw string dates to enforce structural dimension layout
    fact_sales = fact_sales.drop(columns=["OrderDate", "ShipDate"])
    fact_sales.to_csv(config.GOLD_DATA_DIR / "fact_sales.csv", index=False)
    
    logger.info("Gold dimensional files successfully structured and saved.")

# --- 4. Cloud Integration Layer (Azure Blob Upload) ---
def upload_to_azure():
    """
    Syncs local Medallion folders to Azure Blob Storage if configurations exist.
    """
    if not config.AZURE_STORAGE_CONNECTION_STRING:
        logger.info(
            "Azure Storage Connection String not configured. Skipping cloud upload. Local artifacts are preserved."
        )
        return

    logger.info("Initiating cloud synchronization to Azure Blob Storage...")
    try:
        blob_service_client = BlobServiceClient.from_connection_string(config.AZURE_STORAGE_CONNECTION_STRING)
        
        containers = {
            config.AZURE_BRONZE_CONTAINER: config.BRONZE_DATA_DIR,
            config.AZURE_SILVER_CONTAINER: config.SILVER_DATA_DIR,
            config.AZURE_GOLD_CONTAINER: config.GOLD_DATA_DIR
        }

        for container_name, local_dir in containers.items():
            # Create container if it does not exist
            container_client = blob_service_client.get_container_client(container_name)
            try:
                container_client.create_container()
                logger.info(f"Created Azure Container: '{container_name}'")
            except Exception:
                # Container already exists
                pass

            for file_path in local_dir.glob("*.csv"):
                blob_client = blob_service_client.get_blob_client(
                    container=container_name, 
                    blob=file_path.name
                )
                with open(file_path, "rb") as data:
                    blob_client.upload_blob(data, overwrite=True)
                logger.info(f"Uploaded '{file_path.name}' to Container '{container_name}'")
                
        logger.info("Azure cloud storage upload completed successfully.")
    except Exception as ex:
        logger.exception(f"Exception encountered during Azure Blob Storage upload: {ex}")

# --- Main Pipeline Orchestrator ---
def run_pipeline():
    logger.info("==========================================")
    logger.info("Starting Enterprise Python ETL Pipeline")
    logger.info("==========================================")
    try:
        initialize_source_data()
        ingest_to_bronze()
        silver_dfs = run_silver_processing()
        run_gold_processing(silver_dfs)
        upload_to_azure()
        logger.info("==========================================")
        logger.info("ETL Pipeline Execution Finished Successfully")
        logger.info("==========================================")
    except Exception as ex:
        logger.critical(f"ETL Pipeline execution failed catastrophically: {ex}", exc_info=True)
        raise

if __name__ == "__main__":
    run_pipeline()
