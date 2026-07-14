-- ============================================================================
-- SQL Script: stored_procedures.sql
-- Description: Contains data loading, SCD Type 1 & 2 processing, and audit log
--              stored procedures for database orchestration.
-- Target Engine: Azure SQL Database / Synapse SQL Pool
-- ============================================================================

USE Azure_Data_Pipeline;
GO

-- ----------------------------------------------------------------------------
-- 1. PIPELINE RUN LOGGING PROCEDURES
-- ----------------------------------------------------------------------------

-- Procedure: Start Logging a Pipeline Run
CREATE OR ALTER PROCEDURE audit.sp_StartPipelineRun
    @PipelineName VARCHAR(100),
    @RunID INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    
    INSERT INTO audit.PipelineRuns (PipelineName, StartDateTime, Status)
    VALUES (@PipelineName, GETDATE(), 'RUNNING');
    
    SET @RunID = SCOPE_IDENTITY();
END;
GO

-- Procedure: End Logging a Pipeline Run
CREATE OR ALTER PROCEDURE audit.sp_EndPipelineRun
    @RunID INT,
    @Status VARCHAR(20),
    @RecordsIngested INT,
    @RecordsRejected INT,
    @ErrorMessage VARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    
    UPDATE audit.PipelineRuns
    SET EndDateTime = GETDATE(),
        Status = @Status,
        RecordsIngested = @RecordsIngested,
        RecordsRejected = @RecordsRejected,
        ErrorMessage = @ErrorMessage
    WHERE RunID = @RunID;
END;
GO

-- ----------------------------------------------------------------------------
-- 2. DIMENSION MERGE PROCEDURES
-- ----------------------------------------------------------------------------

-- Procedure: Merge DimProduct (SCD Type 1 - Overwrite)
CREATE OR ALTER PROCEDURE dw.sp_MergeDimProduct
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRANSACTION;
    BEGIN TRY
        -- Note: Staging tables are populated by Spark/ADF before calling this.
        -- We assume staging.StgProduct exists. If not, we run safety check.
        IF OBJECT_ID('staging.StgProduct', 'U') IS NULL
        BEGIN
            PRINT 'Staging table staging.StgProduct not found. Exiting.';
            ROLLBACK TRANSACTION;
            RETURN;
        END;

        MERGE dw.DimProduct AS TARGET
        USING staging.StgProduct AS SOURCE
        ON (TARGET.ProductAlternateKey = SOURCE.ProductAlternateKey)
        
        -- When records match, overwrite attributes (SCD Type 1)
        WHEN MATCHED AND (
            TARGET.EnglishProductName <> SOURCE.EnglishProductName OR
            TARGET.StandardCost <> SOURCE.StandardCost OR
            TARGET.ListPrice <> SOURCE.ListPrice OR
            TARGET.Color <> SOURCE.Color OR
            TARGET.ProductCategory <> SOURCE.ProductCategory OR
            TARGET.ProductSubcategory <> SOURCE.ProductSubcategory
        )
        THEN UPDATE SET
            TARGET.EnglishProductName = SOURCE.EnglishProductName,
            TARGET.StandardCost = SOURCE.StandardCost,
            TARGET.ListPrice = SOURCE.ListPrice,
            TARGET.Color = SOURCE.Color,
            TARGET.ProductCategory = SOURCE.ProductCategory,
            TARGET.ProductSubcategory = SOURCE.ProductSubcategory,
            TARGET.UpdatedDate = GETDATE()
            
        -- When records do not exist in Target, insert them
        WHEN NOT MATCHED BY TARGET
        THEN INSERT (ProductAlternateKey, EnglishProductName, StandardCost, ListPrice, Color, ProductCategory, ProductSubcategory)
             VALUES (SOURCE.ProductAlternateKey, SOURCE.EnglishProductName, SOURCE.StandardCost, SOURCE.ListPrice, SOURCE.Color, SOURCE.ProductCategory, SOURCE.ProductSubcategory);
             
        COMMIT TRANSACTION;
        PRINT 'DimProduct merged successfully.';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

-- Procedure: Merge DimCustomer (SCD Type 2 - Historical tracking)
-- Explains how updates expire old rows and insert new ones.
CREATE OR ALTER PROCEDURE dw.sp_MergeDimCustomer
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRANSACTION;
    BEGIN TRY
        IF OBJECT_ID('staging.StgCustomer', 'U') IS NULL
        BEGIN
            PRINT 'Staging table staging.StgCustomer not found. Exiting.';
            ROLLBACK TRANSACTION;
            RETURN;
        END;

        -- Step A: Expire records where details changed (SCD Type 2)
        -- We update the EndDate and set IsActive = 0
        UPDATE TARGET
        SET TARGET.EndDate = GETDATE(),
            TARGET.IsActive = 0,
            TARGET.UpdatedDate = GETDATE()
        FROM dw.DimCustomer TARGET
        INNER JOIN staging.StgCustomer SOURCE 
            ON TARGET.CustomerAlternateID = SOURCE.CustomerAlternateKey
        WHERE TARGET.IsActive = 1
          AND (
               TARGET.EmailAddress <> SOURCE.EmailAddress OR
               TARGET.YearlyIncome <> SOURCE.YearlyIncome OR
               TARGET.FirstName <> SOURCE.FirstName OR
               TARGET.LastName <> SOURCE.LastName
              );

        -- Step B: Insert new records (both entirely new customers AND new versions of changed customers)
        INSERT INTO dw.DimCustomer (CustomerAlternateID, FirstName, LastName, EmailAddress, YearlyIncome, Gender, IsActive, StartDate)
        SELECT 
            SOURCE.CustomerAlternateKey,
            SOURCE.FirstName,
            SOURCE.LastName,
            SOURCE.EmailAddress,
            SOURCE.YearlyIncome,
            SOURCE.Gender,
            1,            -- Active
            GETDATE()     -- Start Date is current run date
        FROM staging.StgCustomer SOURCE
        WHERE NOT EXISTS (
            SELECT 1 
            FROM dw.DimCustomer TARGET
            WHERE TARGET.CustomerAlternateID = SOURCE.CustomerAlternateKey
              AND TARGET.IsActive = 1
        );

        COMMIT TRANSACTION;
        PRINT 'DimCustomer SCD Type 2 merged successfully.';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

-- ----------------------------------------------------------------------------
-- 3. FACT MERGE PROCEDURES
-- ----------------------------------------------------------------------------

-- Procedure: Merge FactInternetSales
CREATE OR ALTER PROCEDURE dw.sp_MergeFactInternetSales
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRANSACTION;
    BEGIN TRY
        IF OBJECT_ID('staging.StgSales', 'U') IS NULL
        BEGIN
            PRINT 'Staging table staging.StgSales not found. Exiting.';
            ROLLBACK TRANSACTION;
            RETURN;
        END;

        -- Merge transactions. If order number & product already exist, overwrite measures (Idempotency).
        -- Otherwise insert.
        MERGE dw.FactInternetSales AS TARGET
        USING staging.StgSales AS SOURCE
        ON (TARGET.SalesOrderNumber = SOURCE.SalesOrderNumber AND TARGET.ProductKey = SOURCE.ProductKey)
        
        WHEN MATCHED AND (
            TARGET.OrderDateKey <> SOURCE.OrderDateKey OR
            TARGET.ShipDateKey <> SOURCE.ShipDateKey OR
            TARGET.CustomerKey <> SOURCE.CustomerKey OR
            TARGET.SalesTerritoryKey <> SOURCE.SalesTerritoryKey OR
            TARGET.EmployeeKey <> SOURCE.EmployeeKey OR
            TARGET.OrderQuantity <> SOURCE.OrderQuantity OR
            TARGET.UnitPrice <> SOURCE.UnitPrice OR
            TARGET.DiscountAmount <> SOURCE.DiscountAmount OR
            TARGET.SalesAmount <> SOURCE.SalesAmount OR
            TARGET.TotalProductCost <> SOURCE.TotalProductCost OR
            TARGET.Freight <> SOURCE.Freight OR
            TARGET.TaxAmt <> SOURCE.TaxAmt
        )
        THEN UPDATE SET
            TARGET.OrderDateKey = SOURCE.OrderDateKey,
            TARGET.ShipDateKey = SOURCE.ShipDateKey,
            TARGET.CustomerKey = SOURCE.CustomerKey,
            TARGET.SalesTerritoryKey = SOURCE.SalesTerritoryKey,
            TARGET.EmployeeKey = SOURCE.EmployeeKey,
            TARGET.OrderQuantity = SOURCE.OrderQuantity,
            TARGET.UnitPrice = SOURCE.UnitPrice,
            TARGET.DiscountAmount = SOURCE.DiscountAmount,
            TARGET.SalesAmount = SOURCE.SalesAmount,
            TARGET.TotalProductCost = SOURCE.TotalProductCost,
            TARGET.Freight = SOURCE.Freight,
            TARGET.TaxAmt = SOURCE.TaxAmt,
            TARGET.GrossProfit = SOURCE.GrossProfit,
            TARGET.UnitProfit = SOURCE.UnitProfit,
            TARGET.InsertedDate = GETDATE()

        WHEN NOT MATCHED BY TARGET
        THEN INSERT (
            SalesOrderNumber, OrderDateKey, ShipDateKey, CustomerKey, ProductKey,
            SalesTerritoryKey, EmployeeKey, OrderQuantity, UnitPrice, DiscountAmount,
            SalesAmount, TotalProductCost, Freight, TaxAmt, GrossProfit, UnitProfit
        )
        VALUES (
            SOURCE.SalesOrderNumber, SOURCE.OrderDateKey, SOURCE.ShipDateKey, SOURCE.CustomerKey, SOURCE.ProductKey,
            SOURCE.SalesTerritoryKey, SOURCE.EmployeeKey, SOURCE.OrderQuantity, SOURCE.UnitPrice, SOURCE.DiscountAmount,
            SOURCE.SalesAmount, SOURCE.TotalProductCost, SOURCE.Freight, SOURCE.TaxAmt, SOURCE.GrossProfit, SOURCE.UnitProfit
        );

        COMMIT TRANSACTION;
        PRINT 'FactInternetSales merged successfully.';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO
