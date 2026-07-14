-- ============================================================================
-- SQL Script: create_tables.sql
-- Description: Creates staging, audit, and dimensional DW tables with
--              primary keys, foreign keys, constraints, and indexes.
-- Target Engine: Azure SQL Database / Synapse SQL Pool
-- ============================================================================

USE Azure_Data_Pipeline;
GO

-- ----------------------------------------------------------------------------
-- 1. AUDIT & INSTRUMENTATION TABLES
-- ----------------------------------------------------------------------------

IF OBJECT_ID('audit.PipelineRuns', 'U') IS NOT NULL DROP TABLE audit.PipelineRuns;
CREATE TABLE audit.PipelineRuns (
    RunID INT IDENTITY(1,1) PRIMARY KEY,
    PipelineName VARCHAR(100) NOT NULL,
    StartDateTime DATETIME DEFAULT GETDATE(),
    EndDateTime DATETIME NULL,
    Status VARCHAR(20) DEFAULT 'RUNNING' CHECK (Status IN ('RUNNING', 'SUCCESS', 'FAILED')),
    RecordsIngested INT DEFAULT 0,
    RecordsRejected INT DEFAULT 0,
    ErrorMessage VARCHAR(MAX) NULL
);
GO

-- ----------------------------------------------------------------------------
-- 2. DIMENSION TABLES (dw Schema)
-- ----------------------------------------------------------------------------

-- A. DimSalesTerritory
IF OBJECT_ID('dw.DimSalesTerritory', 'U') IS NOT NULL DROP TABLE dw.DimSalesTerritory;
CREATE TABLE dw.DimSalesTerritory (
    SalesTerritoryKey INT PRIMARY KEY,
    SalesTerritoryRegion VARCHAR(50) NOT NULL,
    SalesTerritoryCountry VARCHAR(50) NOT NULL,
    SalesTerritoryGroup VARCHAR(50) NOT NULL
);
GO

-- B. DimEmployee
IF OBJECT_ID('dw.DimEmployee', 'U') IS NOT NULL DROP TABLE dw.DimEmployee;
CREATE TABLE dw.DimEmployee (
    EmployeeKey INT PRIMARY KEY,
    ParentEmployeeKey INT NULL,
    FirstName VARCHAR(50) NOT NULL,
    LastName VARCHAR(50) NOT NULL,
    EmployeeFullName VARCHAR(100) NOT NULL,
    Title VARCHAR(50) NOT NULL,
    BaseRate DECIMAL(18,4) NOT NULL,
    InsertedDate DATETIME DEFAULT GETDATE(),
    FOREIGN KEY (ParentEmployeeKey) REFERENCES dw.DimEmployee(EmployeeKey)
);
GO

-- C. DimCustomer
IF OBJECT_ID('dw.DimCustomer', 'U') IS NOT NULL DROP TABLE dw.DimCustomer;
CREATE TABLE dw.DimCustomer (
    CustomerKey INT IDENTITY(1,1) PRIMARY KEY,
    CustomerAlternateID VARCHAR(15) NOT NULL,
    FirstName VARCHAR(50) NOT NULL,
    LastName VARCHAR(50) NOT NULL,
    EmailAddress VARCHAR(50) NOT NULL,
    YearlyIncome DECIMAL(15,2) NOT NULL,
    Gender CHAR(1) NOT NULL CHECK (Gender IN ('M', 'F')),
    IsActive BIT DEFAULT 1, -- Supports SCD Type 2
    StartDate DATETIME DEFAULT GETDATE(),
    EndDate DATETIME NULL,
    InsertedDate DATETIME DEFAULT GETDATE(),
    UpdatedDate DATETIME DEFAULT GETDATE()
);
-- Index on business key for fast lookups during ETL merges
CREATE UNIQUE NONCLUSTERED INDEX UX_DimCustomer_AlternateID 
ON dw.DimCustomer(CustomerAlternateID) 
WHERE IsActive = 1;
GO

-- D. DimProduct
IF OBJECT_ID('dw.DimProduct', 'U') IS NOT NULL DROP TABLE dw.DimProduct;
CREATE TABLE dw.DimProduct (
    ProductKey INT IDENTITY(1,1) PRIMARY KEY,
    ProductAlternateKey VARCHAR(25) NOT NULL,
    EnglishProductName VARCHAR(50) NOT NULL,
    StandardCost DECIMAL(18,4) NOT NULL CHECK (StandardCost >= 0),
    ListPrice DECIMAL(18,4) NOT NULL CHECK (ListPrice >= 0),
    Color VARCHAR(15) NOT NULL,
    ProductCategory VARCHAR(50) NOT NULL,
    ProductSubcategory VARCHAR(50) NOT NULL,
    InsertedDate DATETIME DEFAULT GETDATE(),
    UpdatedDate DATETIME DEFAULT GETDATE()
);
CREATE UNIQUE NONCLUSTERED INDEX UX_DimProduct_AlternateKey 
ON dw.DimProduct(ProductAlternateKey);
GO

-- E. DimDate
IF OBJECT_ID('dw.DimDate', 'U') IS NOT NULL DROP TABLE dw.DimDate;
CREATE TABLE dw.DimDate (
    DateKey INT PRIMARY KEY, -- YYYYMMDD
    FullDate DATE NOT NULL UNIQUE,
    DayOfWeekNumber INT NOT NULL CHECK (DayOfWeekNumber BETWEEN 1 AND 7),
    DayOfWeekName VARCHAR(10) NOT NULL,
    DayOfMonth INT NOT NULL CHECK (DayOfMonth BETWEEN 1 AND 31),
    DayOfYear INT NOT NULL CHECK (DayOfYear BETWEEN 1 AND 366),
    WeekOfYear INT NOT NULL CHECK (WeekOfYear BETWEEN 1 AND 53),
    MonthName VARCHAR(10) NOT NULL,
    MonthNumber INT NOT NULL CHECK (MonthNumber BETWEEN 1 AND 12),
    Quarter INT NOT NULL CHECK (Quarter BETWEEN 1 AND 4),
    Year INT NOT NULL
);
GO

-- ----------------------------------------------------------------------------
-- 3. FACT TABLES (dw Schema)
-- ----------------------------------------------------------------------------

IF OBJECT_ID('dw.FactInternetSales', 'U') IS NOT NULL DROP TABLE dw.FactInternetSales;
CREATE TABLE dw.FactInternetSales (
    SalesOrderNumber VARCHAR(20) NOT NULL,
    OrderDateKey INT NOT NULL,
    ShipDateKey INT NOT NULL,
    CustomerKey INT NOT NULL,
    ProductKey INT NOT NULL,
    SalesTerritoryKey INT NOT NULL,
    EmployeeKey INT NOT NULL,
    OrderQuantity INT NOT NULL CHECK (OrderQuantity > 0),
    UnitPrice DECIMAL(18,4) NOT NULL CHECK (UnitPrice >= 0),
    DiscountAmount DECIMAL(18,4) NOT NULL DEFAULT 0.0 CHECK (DiscountAmount >= 0),
    SalesAmount DECIMAL(18,4) NOT NULL CHECK (SalesAmount >= 0),
    TotalProductCost DECIMAL(18,4) NOT NULL CHECK (TotalProductCost >= 0),
    Freight DECIMAL(18,4) NOT NULL DEFAULT 0.0 CHECK (Freight >= 0),
    TaxAmt DECIMAL(18,4) NOT NULL DEFAULT 0.0 CHECK (TaxAmt >= 0),
    GrossProfit DECIMAL(18,4) NOT NULL,
    UnitProfit DECIMAL(18,4) NOT NULL,
    InsertedDate DATETIME DEFAULT GETDATE(),
    
    -- Composite primary key representing transactional granularity
    CONSTRAINT PK_FactInternetSales PRIMARY KEY (SalesOrderNumber, ProductKey),
    
    -- Foreign keys
    FOREIGN KEY (OrderDateKey) REFERENCES dw.DimDate(DateKey),
    FOREIGN KEY (ShipDateKey) REFERENCES dw.DimDate(DateKey),
    FOREIGN KEY (CustomerKey) REFERENCES dw.DimCustomer(CustomerKey),
    FOREIGN KEY (ProductKey) REFERENCES dw.DimProduct(ProductKey),
    FOREIGN KEY (SalesTerritoryKey) REFERENCES dw.DimSalesTerritory(SalesTerritoryKey),
    FOREIGN KEY (EmployeeKey) REFERENCES dw.DimEmployee(EmployeeKey)
);

-- Analytical indexes on Fact Foreign Keys to optimize star join queries
CREATE NONCLUSTERED INDEX IX_FactInternetSales_OrderDateKey ON dw.FactInternetSales(OrderDateKey);
CREATE NONCLUSTERED INDEX IX_FactInternetSales_CustomerKey ON dw.FactInternetSales(CustomerKey);
CREATE NONCLUSTERED INDEX IX_FactInternetSales_ProductKey ON dw.FactInternetSales(ProductKey);
CREATE NONCLUSTERED INDEX IX_FactInternetSales_SalesTerritoryKey ON dw.FactInternetSales(SalesTerritoryKey);
CREATE NONCLUSTERED INDEX IX_FactInternetSales_EmployeeKey ON dw.FactInternetSales(EmployeeKey);
GO

PRINT 'Data Warehouse tables and indexes created successfully.';
GO
