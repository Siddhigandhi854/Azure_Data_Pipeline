-- ============================================================================
-- SQL Script: views.sql
-- Description: Creates consolidated, reporting-ready views designed to
--              act as the serving layer for Power BI dashboard connections.
-- Target Engine: Azure SQL Database / Synapse SQL Pool
-- ============================================================================

USE Azure_Data_Pipeline;
GO

-- ----------------------------------------------------------------------------
-- 1. Consolidated Sales Detail View
-- ----------------------------------------------------------------------------
CREATE OR ALTER VIEW dw.v_InternetSalesDetail
AS
SELECT 
    f.SalesOrderNumber,
    d.FullDate AS OrderDate,
    d.CalendarYear AS OrderYear,
    d.MonthName AS OrderMonthName,
    d.CalendarQuarter AS OrderQuarter,
    ds.FullDate AS ShipDate,
    c.CustomerAlternateID AS CustomerID,
    c.FirstName + ' ' + c.LastName AS CustomerFullName,
    c.EmailAddress AS CustomerEmail,
    c.YearlyIncome AS CustomerYearlyIncome,
    c.Gender AS CustomerGender,
    p.ProductAlternateKey AS ProductSKU,
    p.EnglishProductName AS ProductName,
    p.ProductCategory AS ProductCategory,
    p.ProductSubcategory AS ProductSubcategory,
    t.SalesTerritoryRegion AS TerritoryRegion,
    t.SalesTerritoryCountry AS TerritoryCountry,
    t.SalesTerritoryGroup AS TerritoryGroup,
    e.EmployeeFullName AS SalesRepName,
    e.Title AS SalesRepTitle,
    f.OrderQuantity,
    f.UnitPrice,
    f.DiscountAmount,
    f.SalesAmount AS Revenue,
    f.TotalProductCost AS StandardCost,
    f.Freight,
    f.TaxAmt AS TaxAmount,
    f.GrossProfit,
    f.UnitProfit
FROM dw.FactInternetSales f
INNER JOIN dw.DimDate d ON f.OrderDateKey = d.DateKey
INNER JOIN dw.DimDate ds ON f.ShipDateKey = ds.DateKey
INNER JOIN dw.DimCustomer c ON f.CustomerKey = c.CustomerKey
INNER JOIN dw.DimProduct p ON f.ProductKey = p.ProductKey
INNER JOIN dw.DimSalesTerritory t ON f.SalesTerritoryKey = t.SalesTerritoryKey
INNER JOIN dw.DimEmployee e ON f.EmployeeKey = e.EmployeeKey;
GO

-- ----------------------------------------------------------------------------
-- 2. Product Performance Summary View
-- ----------------------------------------------------------------------------
CREATE OR ALTER VIEW dw.v_ProductPerformance
AS
SELECT 
    p.ProductCategory,
    p.ProductSubcategory,
    p.EnglishProductName AS ProductName,
    SUM(f.OrderQuantity) AS TotalUnitsSold,
    SUM(f.SalesAmount) AS TotalRevenue,
    SUM(f.TotalProductCost) AS TotalCost,
    SUM(f.GrossProfit) AS TotalGrossProfit,
    CASE 
        WHEN SUM(f.SalesAmount) > 0 THEN ROUND((SUM(f.GrossProfit) / SUM(f.SalesAmount)) * 100, 2)
        ELSE 0.0 
    END AS ProfitMarginPercent,
    COUNT(DISTINCT f.SalesOrderNumber) AS UniqueOrderCount
FROM dw.FactInternetSales f
INNER JOIN dw.DimProduct p ON f.ProductKey = p.ProductKey
GROUP BY p.ProductCategory, p.ProductSubcategory, p.EnglishProductName;
GO

-- ----------------------------------------------------------------------------
-- 3. Customer Performance Summary View
-- ----------------------------------------------------------------------------
CREATE OR ALTER VIEW dw.v_CustomerPerformance
AS
SELECT 
    c.CustomerAlternateID AS CustomerID,
    c.FirstName + ' ' + c.LastName AS CustomerFullName,
    c.EmailAddress,
    c.YearlyIncome,
    c.Gender,
    SUM(f.SalesAmount) AS LifetimeValue,
    COUNT(DISTINCT f.SalesOrderNumber) AS TotalOrdersPlaced,
    SUM(f.OrderQuantity) AS TotalItemsPurchased,
    MAX(d.FullDate) AS LastPurchaseDate
FROM dw.FactInternetSales f
INNER JOIN dw.DimCustomer c ON f.CustomerKey = c.CustomerKey
INNER JOIN dw.DimDate d ON f.OrderDateKey = d.DateKey
GROUP BY c.CustomerAlternateID, c.FirstName, c.LastName, c.EmailAddress, c.YearlyIncome, c.Gender;
GO

-- ----------------------------------------------------------------------------
-- 4. Regional Profitability View
-- ----------------------------------------------------------------------------
CREATE OR ALTER VIEW dw.v_RegionalPerformance
AS
SELECT 
    t.SalesTerritoryGroup AS TerritoryGroup,
    t.SalesTerritoryCountry AS TerritoryCountry,
    t.SalesTerritoryRegion AS TerritoryRegion,
    SUM(f.SalesAmount) AS TotalRevenue,
    SUM(f.GrossProfit) AS TotalProfit,
    CASE 
        WHEN SUM(f.SalesAmount) > 0 THEN ROUND((SUM(f.GrossProfit) / SUM(f.SalesAmount)) * 100, 2)
        ELSE 0.0 
    END AS ProfitMarginPercent,
    SUM(f.Freight) AS TotalFreightCost,
    COUNT(DISTINCT f.CustomerKey) AS ActiveCustomerCount
FROM dw.FactInternetSales f
INNER JOIN dw.DimSalesTerritory t ON f.SalesTerritoryKey = t.SalesTerritoryKey
GROUP BY t.SalesTerritoryGroup, t.SalesTerritoryCountry, t.SalesTerritoryRegion;
GO

PRINT 'Reporting Views successfully configured.';
GO
